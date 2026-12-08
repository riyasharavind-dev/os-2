#include "FileIndexService.hpp"

#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QSet>
#include <QStandardPaths>
#include <QVariantMap>

namespace os::shell {

namespace {

QString formatSize(qint64 bytes) {
    if (bytes < 1024) return QString::number(bytes) + QStringLiteral(" B");
    if (bytes < 1024 * 1024) return QString::number(bytes / 1024.0, 'f', 1) + QStringLiteral(" KB");
    if (bytes < 1024LL * 1024 * 1024) return QString::number(bytes / (1024.0 * 1024.0), 'f', 1) + QStringLiteral(" MB");
    return QString::number(bytes / (1024.0 * 1024.0 * 1024.0), 'f', 1) + QStringLiteral(" GB");
}

} // namespace

FileIndexService::FileIndexService(QObject* parent)
    : QObject(parent) {
    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, [this](const QString&) {
        emit indexChanged();
    });
    rebuildWatches();
}

void FileIndexService::setHomeRootForTesting(const QString& rootDir) {
    homeRootOverride_ = rootDir;
    rebuildWatches();
    emit indexChanged();
}

QString FileIndexService::downloadsDir() const {
    return categoryDir(QStringLiteral("downloads"));
}

QString FileIndexService::categoryDir(const QString& categoryId) const {
    const QString home = homeRootOverride_.isEmpty() ? QDir::homePath() : homeRootOverride_;
    if (!homeRootOverride_.isEmpty()) {
        if (categoryId == QStringLiteral("downloads")) return home + QStringLiteral("/Downloads");
        if (categoryId == QStringLiteral("videos")) return home + QStringLiteral("/Videos");
        if (categoryId == QStringLiteral("music")) return home + QStringLiteral("/Music");
        if (categoryId == QStringLiteral("documents")) return home + QStringLiteral("/Documents");
        if (categoryId == QStringLiteral("pictures")) return home + QStringLiteral("/Pictures");
        if (categoryId == QStringLiteral("desktop")) return home + QStringLiteral("/Desktop");
        return home;
    }

    auto resolve = [&](QStandardPaths::StandardLocation loc, const QString& fallback) {
        const QString p = QStandardPaths::writableLocation(loc);
        return p.isEmpty() ? (home + QStringLiteral("/") + fallback) : p;
    };

    if (categoryId == QStringLiteral("downloads")) return resolve(QStandardPaths::DownloadLocation, QStringLiteral("Downloads"));
    if (categoryId == QStringLiteral("videos")) return resolve(QStandardPaths::MoviesLocation, QStringLiteral("Videos"));
    if (categoryId == QStringLiteral("music")) return resolve(QStandardPaths::MusicLocation, QStringLiteral("Music"));
    if (categoryId == QStringLiteral("documents")) return resolve(QStandardPaths::DocumentsLocation, QStringLiteral("Documents"));
    if (categoryId == QStringLiteral("pictures")) return resolve(QStandardPaths::PicturesLocation, QStringLiteral("Pictures"));
    if (categoryId == QStringLiteral("desktop")) return resolve(QStandardPaths::DesktopLocation, QStringLiteral("Desktop"));
    return home;
}

QString FileIndexService::categorizeFile(const QFileInfo& fi) {
    if (fi.isDir()) {
        return QStringLiteral("folder");
    }
    const QString ext = fi.suffix().toLower();
    static const QSet<QString> videos = {"mp4", "mkv", "avi", "mov", "webm", "m4v", "flv", "wmv"};
    static const QSet<QString> music = {"mp3", "wav", "ogg", "flac", "aac", "m4a", "opus", "wma"};
    static const QSet<QString> docs = {"pdf", "txt", "md", "doc", "docx", "odt", "rtf", "csv", "xls", "xlsx", "ppt", "pptx", "log"};
    static const QSet<QString> images = {"png", "jpg", "jpeg", "gif", "bmp", "webp", "svg", "ico", "tiff"};

    if (videos.contains(ext)) return QStringLiteral("videos");
    if (music.contains(ext)) return QStringLiteral("music");
    if (docs.contains(ext)) return QStringLiteral("documents");
    if (images.contains(ext)) return QStringLiteral("pictures");
    return QStringLiteral("downloads");
}

QString FileIndexService::uniqueFilePath(const QString& dirPath, const QString& fileName) {
    QDir dir(dirPath);
    QString candidate = dir.filePath(fileName);
    if (!QFileInfo::exists(candidate) && !QFileInfo::exists(candidate + QStringLiteral(".part"))) {
        return candidate;
    }
    QFileInfo fi(fileName);
    const QString base = fi.completeBaseName().isEmpty() ? QStringLiteral("download") : fi.completeBaseName();
    const QString suffix = fi.suffix().isEmpty() ? QString() : (QStringLiteral(".") + fi.suffix());
    for (int i = 1; i < 1000; ++i) {
        const QString alt = QStringLiteral("%1 (%2)%3").arg(base).arg(i).arg(suffix);
        candidate = dir.filePath(alt);
        if (!QFileInfo::exists(candidate) && !QFileInfo::exists(candidate + QStringLiteral(".part"))) {
            return candidate;
        }
    }
    return candidate;
}

void FileIndexService::rebuildWatches() {
    if (!watcher_.directories().isEmpty()) {
        watcher_.removePaths(watcher_.directories());
    }
    for (const QString& cat : {QStringLiteral("downloads"), QStringLiteral("videos"),
                               QStringLiteral("music"), QStringLiteral("documents"),
                               QStringLiteral("pictures"), QStringLiteral("desktop")}) {
        const QString p = categoryDir(cat);
        if (QDir(p).exists()) {
            watcher_.addPath(p);
        }
    }
}

void FileIndexService::refresh() {
    rebuildWatches();
    emit indexChanged();
}

QVariantList FileIndexService::entriesForCategory(const QString& categoryId) const {
    QVariantList results;
    QSet<QString> seenCanonical;

    // Downloads shows all physical files in Downloads (excluding incomplete .part downloads)
    if (categoryId == QStringLiteral("downloads")) {
        const QString dlDir = downloadsDir();
        QDir dir(dlDir);
        if (!dir.exists()) {
            return results;
        }
        const QFileInfoList infoList = dir.entryInfoList(
            QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot,
            QDir::DirsFirst | QDir::IgnoreCase | QDir::Name);
        for (const QFileInfo& fi : infoList) {
            if (!fi.isDir() && (fi.fileName().endsWith(QStringLiteral(".part"), Qt::CaseInsensitive) ||
                                fi.fileName().endsWith(QStringLiteral(".crdownload"), Qt::CaseInsensitive))) {
                continue;
            }
            QVariantMap item;
            item.insert(QStringLiteral("name"), fi.fileName());
            item.insert(QStringLiteral("path"), fi.absoluteFilePath());
            item.insert(QStringLiteral("isDir"), fi.isDir());
            item.insert(QStringLiteral("category"), categorizeFile(fi));
            item.insert(QStringLiteral("sizeBytes"), fi.isDir() ? qint64(-1) : fi.size());
            item.insert(QStringLiteral("sizeText"), fi.isDir() ? QStringLiteral("Folder") : formatSize(fi.size()));
            item.insert(QStringLiteral("modifiedMs"), fi.lastModified().toMSecsSinceEpoch());
            item.insert(QStringLiteral("modifiedText"), fi.lastModified().toString(QStringLiteral("MMM d, yyyy")));
            results.append(item);
        }
        return results;
    }

    // Smart virtual category views: scan category's own directory AND Downloads directory
    const QStringList scanDirs = {categoryDir(categoryId), downloadsDir()};
    for (const QString& scanRoot : scanDirs) {
        QDir dir(scanRoot);
        if (!dir.exists()) {
            continue;
        }
        const bool isCategoryOwnDir = (scanRoot == categoryDir(categoryId));
        QDirIterator it(scanRoot,
                        QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot,
                        QDirIterator::Subdirectories);
        while (it.hasNext()) {
            it.next();
            const QFileInfo fi = it.fileInfo();
            if (fi.isDir()) {
                if (isCategoryOwnDir && fi.absolutePath() == scanRoot) {
                    const QString canon = fi.canonicalFilePath().isEmpty() ? fi.absoluteFilePath() : fi.canonicalFilePath();
                    if (!seenCanonical.contains(canon)) {
                        seenCanonical.insert(canon);
                        QVariantMap item;
                        item.insert(QStringLiteral("name"), fi.fileName());
                        item.insert(QStringLiteral("path"), fi.absoluteFilePath());
                        item.insert(QStringLiteral("isDir"), true);
                        item.insert(QStringLiteral("category"), QStringLiteral("folder"));
                        item.insert(QStringLiteral("sizeBytes"), qint64(-1));
                        item.insert(QStringLiteral("sizeText"), QStringLiteral("Folder"));
                        item.insert(QStringLiteral("modifiedMs"), fi.lastModified().toMSecsSinceEpoch());
                        item.insert(QStringLiteral("modifiedText"), fi.lastModified().toString(QStringLiteral("MMM d, yyyy")));
                        results.append(item);
                    }
                }
                continue;
            }
            if (fi.fileName().endsWith(QStringLiteral(".part"), Qt::CaseInsensitive) ||
                fi.fileName().endsWith(QStringLiteral(".crdownload"), Qt::CaseInsensitive)) {
                continue;
            }
            if (categorizeFile(fi) != categoryId) {
                continue;
            }
            const QString canon = fi.canonicalFilePath().isEmpty() ? fi.absoluteFilePath() : fi.canonicalFilePath();
            if (seenCanonical.contains(canon)) {
                continue;
            }
            seenCanonical.insert(canon);

            QVariantMap item;
            item.insert(QStringLiteral("name"), fi.fileName());
            item.insert(QStringLiteral("path"), fi.absoluteFilePath());
            item.insert(QStringLiteral("isDir"), false);
            item.insert(QStringLiteral("category"), categoryId);
            item.insert(QStringLiteral("sizeBytes"), fi.size());
            item.insert(QStringLiteral("sizeText"), formatSize(fi.size()));
            item.insert(QStringLiteral("modifiedMs"), fi.lastModified().toMSecsSinceEpoch());
            item.insert(QStringLiteral("modifiedText"), fi.lastModified().toString(QStringLiteral("MMM d, yyyy")));
            results.append(item);
        }
    }

    return results;
}

} // namespace os::shell
