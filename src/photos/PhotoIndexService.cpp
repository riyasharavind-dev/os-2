#include "PhotoIndexService.hpp"
#include "PhotoDecoder.hpp"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QStandardPaths>
#include <QtConcurrent/QtConcurrentRun>

#include <algorithm>

namespace os::photos {

namespace {

QPair<QList<PhotoEntry>, QStringList> performScan(const QStringList& roots,
                                                  const QHash<QString, PhotoEntry>& cachedByPath,
                                                  const QSet<QString>& favs) {
    QList<PhotoEntry> found;
    QSet<QString> seenPaths;
    QSet<QString> watchedDirs;

    const QDate today = QDate::currentDate();

    for (const QString& root : roots) {
        QDir rootDir(root);
        if (!rootDir.exists() || !QFileInfo(root).isReadable()) {
            continue;
        }
        watchedDirs.insert(QFileInfo(root).absoluteFilePath());

        QDirIterator it(root, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            it.next();
            const QFileInfo fi = it.fileInfo();
            if (fi.isSymLink()) {
                continue;
            }
            if (fi.isDir()) {
                const QString dname = fi.fileName();
                if (dname.startsWith('.') ||
                    dname == QStringLiteral("node_modules") ||
                    dname == QStringLiteral("Trash") ||
                    dname == QStringLiteral(".git")) {
                    continue;
                }
                if (fi.isReadable()) {
                    watchedDirs.insert(fi.absoluteFilePath());
                }
                continue;
            }

            // Skip files inside hidden directories
            const QString absPath = fi.absoluteFilePath();
            if (absPath.contains(QStringLiteral("/.")) || absPath.contains(QStringLiteral("\\."))) {
                continue;
            }
            if (!PhotoDecoder::isKnownImageExtension(fi.suffix()) || !fi.isReadable()) {
                continue;
            }
            if (seenPaths.contains(absPath)) {
                continue;
            }
            seenPaths.insert(absPath);

            const qint64 mtime = fi.lastModified().toMSecsSinceEpoch();
            const qint64 fsize = fi.size();
            PhotoEntry entry;
            if (cachedByPath.contains(absPath)) {
                const PhotoEntry& prev = cachedByPath[absPath];
                if (prev.modifiedMs == mtime && prev.fileSizeBytes == fsize && prev.width > 0) {
                    entry = prev;
                    entry.favourite = favs.contains(absPath);
                    found.append(entry);
                    continue;
                }
            }

            const PhotoMetadata meta = PhotoDecoder::probeMetadata(absPath);
            entry.filePath = absPath;
            entry.fileName = fi.fileName();
            entry.folderPath = fi.absolutePath();
            entry.folderName = QFileInfo(entry.folderPath).fileName();
            if (entry.folderName.isEmpty()) {
                entry.folderName = entry.folderPath;
            }
            entry.format = meta.format;
            entry.width = meta.width;
            entry.height = meta.height;
            entry.fileSizeBytes = fsize;
            entry.modifiedMs = mtime;
            entry.animated = meta.animated;
            entry.favourite = favs.contains(absPath);

            const QDate d = QDateTime::fromMSecsSinceEpoch(mtime).date();
            if (d == today) {
                entry.dateGroup = QStringLiteral("Today");
            } else if (d == today.addDays(-1)) {
                entry.dateGroup = QStringLiteral("Yesterday");
            } else {
                entry.dateGroup = d.toString(QStringLiteral("MMMM yyyy"));
            }
            found.append(entry);
        }
    }

    std::sort(found.begin(), found.end(), [](const PhotoEntry& a, const PhotoEntry& b) {
        if (a.modifiedMs != b.modifiedMs) {
            return a.modifiedMs > b.modifiedMs;
        }
        return a.fileName.toLower() < b.fileName.toLower();
    });

    return {found, watchedDirs.values()};
}

} // namespace

PhotoIndexService::PhotoIndexService(QObject* parent)
    : QObject(parent),
      homeRoot_(QDir::homePath()) {
    settingsPath_ = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) +
                    QStringLiteral("/os/photos.conf");
    cacheDir_ = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) +
                QStringLiteral("/os/photos");

    loadPreferences();
    loadCachedIndex();

    rescanDebounce_.setSingleShot(true);
    rescanDebounce_.setInterval(350);
    connect(&rescanDebounce_, &QTimer::timeout, this, &PhotoIndexService::scanAsync);

    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, [this](const QString&) {
        rescanDebounce_.start();
    });
}

PhotoIndexService::~PhotoIndexService() {
    rescanDebounce_.stop();
    if (scanWatcher_) {
        scanWatcher_->waitForFinished();
        delete scanWatcher_;
        scanWatcher_ = nullptr;
    }
}

void PhotoIndexService::setHomeRootForTesting(const QString& rootDir) {
    homeRoot_ = rootDir;
}

void PhotoIndexService::setSettingsPathForTesting(const QString& path) {
    settingsPath_ = path;
    loadPreferences();
    rebuildDerivedLists();
}

void PhotoIndexService::setCacheDirForTesting(const QString& dir) {
    cacheDir_ = dir;
}

QVariantList PhotoIndexService::photos() const {
    return photosVariant_;
}

QStringList PhotoIndexService::approvedScanRoots() const {
    const QStringList candidates = {
        QDir(homeRoot_).filePath(QStringLiteral("Pictures")),
        QDir(homeRoot_).filePath(QStringLiteral("Downloads")),
        QDir(homeRoot_).filePath(QStringLiteral("Desktop")),
        QDir(homeRoot_).filePath(QStringLiteral("Documents"))
    };
    QStringList roots;
    for (const QString& c : candidates) {
        if (QDir(c).exists() && !roots.contains(c)) {
            roots.append(c);
        }
    }
    for (const QString& custom : customFolders_) {
        if (QDir(custom).exists() && !roots.contains(custom)) {
            roots.append(custom);
        }
    }
    return roots;
}

bool PhotoIndexService::isExcludedDirName(const QString& name) {
    return name.startsWith('.') ||
           name == QStringLiteral("node_modules") ||
           name == QStringLiteral("Trash");
}

QString PhotoIndexService::computeDateGroup(qint64 modifiedMs, const QDate& today) {
    const QDate d = QDateTime::fromMSecsSinceEpoch(modifiedMs).date();
    if (d == today) return QStringLiteral("Today");
    if (d == today.addDays(-1)) return QStringLiteral("Yesterday");
    return d.toString(QStringLiteral("MMMM yyyy"));
}

QVariantMap PhotoIndexService::entryToVariant(const PhotoEntry& e) {
    QVariantMap m;
    m.insert(QStringLiteral("filePath"), e.filePath);
    m.insert(QStringLiteral("fileName"), e.fileName);
    m.insert(QStringLiteral("folderPath"), e.folderPath);
    m.insert(QStringLiteral("folderName"), e.folderName);
    m.insert(QStringLiteral("format"), e.format);
    m.insert(QStringLiteral("width"), e.width);
    m.insert(QStringLiteral("height"), e.height);
    m.insert(QStringLiteral("fileSizeBytes"), e.fileSizeBytes);
    m.insert(QStringLiteral("modifiedMs"), e.modifiedMs);
    m.insert(QStringLiteral("animated"), e.animated);
    m.insert(QStringLiteral("favourite"), e.favourite);
    m.insert(QStringLiteral("dateGroup"), e.dateGroup);
    m.insert(QStringLiteral("thumbUrl"),
             QStringLiteral("image://photothumb/") + QString::fromUtf8(QUrl::toPercentEncoding(e.filePath)));
    return m;
}

void PhotoIndexService::loadPreferences() {
    QSettings settings(settingsPath_, QSettings::IniFormat);
    const QStringList favList = settings.value(QStringLiteral("favourites/paths")).toStringList();
    favouritePaths_ = QSet<QString>(favList.begin(), favList.end());
    customFolders_ = settings.value(QStringLiteral("folders/custom")).toStringList();
    emit foldersChanged();
}

void PhotoIndexService::savePreferences() const {
    QDir().mkpath(QFileInfo(settingsPath_).absolutePath());
    QSettings settings(settingsPath_, QSettings::IniFormat);
    settings.setValue(QStringLiteral("favourites/paths"), QStringList(favouritePaths_.values()));
    settings.setValue(QStringLiteral("folders/custom"), customFolders_);
    settings.sync();
}

void PhotoIndexService::loadCachedIndex() {
    const QString indexFile = QDir(cacheDir_).filePath(QStringLiteral("index.json"));
    QFile f(indexFile);
    if (!f.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isArray()) {
        return;
    }
    const QDate today = QDate::currentDate();
    QList<PhotoEntry> loaded;
    for (const QJsonValue& v : doc.array()) {
        const QJsonObject o = v.toObject();
        const QString path = o.value(QStringLiteral("filePath")).toString();
        if (path.isEmpty() || !QFileInfo::exists(path)) {
            continue;
        }
        PhotoEntry e;
        e.filePath = path;
        e.fileName = o.value(QStringLiteral("fileName")).toString();
        e.folderPath = o.value(QStringLiteral("folderPath")).toString();
        e.folderName = o.value(QStringLiteral("folderName")).toString();
        e.format = o.value(QStringLiteral("format")).toString();
        e.width = o.value(QStringLiteral("width")).toInt();
        e.height = o.value(QStringLiteral("height")).toInt();
        e.fileSizeBytes = static_cast<qint64>(o.value(QStringLiteral("fileSizeBytes")).toDouble());
        e.modifiedMs = static_cast<qint64>(o.value(QStringLiteral("modifiedMs")).toDouble());
        e.animated = o.value(QStringLiteral("animated")).toBool();
        e.favourite = favouritePaths_.contains(path);
        e.dateGroup = computeDateGroup(e.modifiedMs, today);
        loaded.append(e);
    }
    entries_ = std::move(loaded);
    rebuildDerivedLists();
    emit indexChanged();
}

void PhotoIndexService::saveCachedIndex() const {
    if (cacheDir_.isEmpty()) {
        return;
    }
    QDir().mkpath(cacheDir_);
    QJsonArray arr;
    for (const PhotoEntry& e : entries_) {
        QJsonObject o;
        o.insert(QStringLiteral("filePath"), e.filePath);
        o.insert(QStringLiteral("fileName"), e.fileName);
        o.insert(QStringLiteral("folderPath"), e.folderPath);
        o.insert(QStringLiteral("folderName"), e.folderName);
        o.insert(QStringLiteral("format"), e.format);
        o.insert(QStringLiteral("width"), e.width);
        o.insert(QStringLiteral("height"), e.height);
        o.insert(QStringLiteral("fileSizeBytes"), static_cast<double>(e.fileSizeBytes));
        o.insert(QStringLiteral("modifiedMs"), static_cast<double>(e.modifiedMs));
        o.insert(QStringLiteral("animated"), e.animated);
        arr.append(o);
    }
    QFile f(QDir(cacheDir_).filePath(QStringLiteral("index.json")));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(arr).toJson(QJsonDocument::Compact));
    }
}

void PhotoIndexService::scanAsync() {
    if (scanning_) {
        return;
    }
    scanning_ = true;
    emit scanningChanged();

    QHash<QString, PhotoEntry> cachedMap;
    for (const PhotoEntry& e : entries_) {
        cachedMap.insert(e.filePath, e);
    }
    const QStringList roots = approvedScanRoots();
    const QSet<QString> favs = favouritePaths_;

    if (!scanWatcher_) {
        scanWatcher_ = new QFutureWatcher<QPair<QList<PhotoEntry>, QStringList>>(this);
        connect(scanWatcher_, &QFutureWatcher<QPair<QList<PhotoEntry>, QStringList>>::finished,
                this, [this]() {
            const auto res = scanWatcher_->result();
            applyScanResults(res.first, res.second);
            scanning_ = false;
            emit scanningChanged();
        });
    }

    scanWatcher_->setFuture(QtConcurrent::run([roots, cachedMap, favs]() {
        return performScan(roots, cachedMap, favs);
    }));
}

void PhotoIndexService::scanNow() {
    QHash<QString, PhotoEntry> cachedMap;
    for (const PhotoEntry& e : entries_) {
        cachedMap.insert(e.filePath, e);
    }
    const auto res = performScan(approvedScanRoots(), cachedMap, favouritePaths_);
    applyScanResults(res.first, res.second);
}

void PhotoIndexService::applyScanResults(const QList<PhotoEntry>& nextEntries,
                                         const QStringList& watchedDirs) {
    entries_ = nextEntries;
    const QStringList currentWatched = watcher_.directories();
    if (!currentWatched.isEmpty()) {
        watcher_.removePaths(currentWatched);
    }
    for (const QString& d : watchedDirs) {
        if (QDir(d).exists()) {
            watcher_.addPath(d);
        }
    }
    rebuildDerivedLists();
    saveCachedIndex();
    emit indexChanged();
}

void PhotoIndexService::rebuildDerivedLists() {
    photosVariant_.clear();
    recentVariant_.clear();
    favouritesVariant_.clear();

    struct AlbumAcc {
        QString folderPath;
        QString folderName;
        QString coverPath;
        QString coverThumb;
        int count = 0;
    };
    QHash<QString, AlbumAcc> albumMap;

    for (int i = 0; i < entries_.size(); ++i) {
        entries_[i].favourite = favouritePaths_.contains(entries_[i].filePath);
        const QVariantMap vm = entryToVariant(entries_[i]);
        photosVariant_.append(vm);
        if (i < 50) {
            recentVariant_.append(vm);
        }
        if (entries_[i].favourite) {
            favouritesVariant_.append(vm);
        }

        if (!albumMap.contains(entries_[i].folderPath)) {
            AlbumAcc acc;
            acc.folderPath = entries_[i].folderPath;
            acc.folderName = entries_[i].folderName;
            acc.coverPath = entries_[i].filePath;
            acc.coverThumb = vm.value(QStringLiteral("thumbUrl")).toString();
            acc.count = 1;
            albumMap.insert(entries_[i].folderPath, acc);
        } else {
            albumMap[entries_[i].folderPath].count += 1;
        }
    }

    QList<AlbumAcc> albumList = albumMap.values();
    std::sort(albumList.begin(), albumList.end(), [](const AlbumAcc& a, const AlbumAcc& b) {
        return a.folderName.toLower() < b.folderName.toLower();
    });
    albumsVariant_.clear();
    for (const AlbumAcc& a : albumList) {
        QVariantMap am;
        am.insert(QStringLiteral("folderPath"), a.folderPath);
        am.insert(QStringLiteral("folderName"), a.folderName);
        am.insert(QStringLiteral("coverPath"), a.coverPath);
        am.insert(QStringLiteral("coverThumb"), a.coverThumb);
        am.insert(QStringLiteral("count"), a.count);
        albumsVariant_.append(am);
    }
}

bool PhotoIndexService::addCustomFolder(const QString& folderPath) {
    const QFileInfo fi(folderPath.trimmed());
    if (!fi.exists() || !fi.isDir() || !fi.isReadable()) {
        return false;
    }
    const QString abs = fi.absoluteFilePath();
    if (!customFolders_.contains(abs)) {
        customFolders_.append(abs);
        savePreferences();
        emit foldersChanged();
    }
    scanAsync();
    return true;
}

void PhotoIndexService::removeCustomFolder(const QString& folderPath) {
    if (customFolders_.removeAll(folderPath) > 0) {
        savePreferences();
        emit foldersChanged();
        scanAsync();
    }
}

bool PhotoIndexService::isFavourite(const QString& filePath) const {
    return favouritePaths_.contains(QFileInfo(filePath).absoluteFilePath());
}

void PhotoIndexService::setFavourite(const QString& filePath, bool fav) {
    const QString abs = QFileInfo(filePath).absoluteFilePath();
    if (abs.isEmpty()) {
        return;
    }
    if (fav) {
        favouritePaths_.insert(abs);
    } else {
        favouritePaths_.remove(abs);
    }
    savePreferences();
    rebuildDerivedLists();
    emit indexChanged();
}

void PhotoIndexService::toggleFavourite(const QString& filePath) {
    setFavourite(filePath, !isFavourite(filePath));
}

QVariantList PhotoIndexService::filterPhotos(const QString& section,
                                             const QString& albumPath,
                                             const QString& query) const {
    const QString q = query.trimmed().toLower();
    const QVariantList* source = &photosVariant_;
    if (section == QStringLiteral("recent")) {
        source = &recentVariant_;
    } else if (section == QStringLiteral("favourites")) {
        source = &favouritesVariant_;
    }

    QVariantList out;
    for (const QVariant& v : *source) {
        const QVariantMap m = v.toMap();
        if (section == QStringLiteral("albums") && !albumPath.isEmpty()) {
            if (m.value(QStringLiteral("folderPath")).toString() != albumPath) {
                continue;
            }
        }
        if (!q.isEmpty()) {
            const QString name = m.value(QStringLiteral("fileName")).toString().toLower();
            const QString folder = m.value(QStringLiteral("folderName")).toString().toLower();
            const QString fmt = m.value(QStringLiteral("format")).toString().toLower();
            if (!name.contains(q) && !folder.contains(q) && !fmt.contains(q)) {
                continue;
            }
        }
        out.append(m);
    }
    return out;
}

} // namespace os::photos
