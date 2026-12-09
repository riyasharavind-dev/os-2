#include "FilesController.hpp"
#include "FileIndexService.hpp"
#include "PhotoDecoder.hpp"
#include "StorageMonitor.hpp"

#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QPair>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>
#include <QVariantMap>

#include <algorithm>

namespace os::shell {

namespace {

QString formatFileSize(qint64 bytes) {
    if (bytes < 1024) {
        return QString::number(bytes) + QStringLiteral(" B");
    }
    if (bytes < 1024 * 1024) {
        return QString::number(bytes / 1024.0, 'f', 1) + QStringLiteral(" KB");
    }
    if (bytes < 1024LL * 1024 * 1024) {
        return QString::number(bytes / (1024.0 * 1024.0), 'f', 1) + QStringLiteral(" MB");
    }
    return QString::number(bytes / (1024.0 * 1024.0 * 1024.0), 'f', 1) + QStringLiteral(" GB");
}

QString formatPermissions(const QFileInfo& fi) {
    const auto p = fi.permissions();
    auto bit = [&](QFileDevice::Permission perm, QChar ch) {
        return p.testFlag(perm) ? ch : QChar('-');
    };
    return QString(fi.isDir() ? QChar('d') : QChar('-')) +
           bit(QFileDevice::ReadOwner, 'r') + bit(QFileDevice::WriteOwner, 'w') + bit(QFileDevice::ExeOwner, 'x') +
           bit(QFileDevice::ReadGroup, 'r') + bit(QFileDevice::WriteGroup, 'w') + bit(QFileDevice::ExeGroup, 'x') +
           bit(QFileDevice::ReadOther, 'r') + bit(QFileDevice::WriteOther, 'w') + bit(QFileDevice::ExeOther, 'x');
}

} // namespace

FilesController::FilesController(StorageMonitor* storageMonitor,
                                 FileIndexService* fileIndex,
                                 QObject* parent)
    : QObject(parent),
      storageMonitor_(storageMonitor),
      fileIndex_(fileIndex) {
    if (fileIndex_) {
        connect(fileIndex_, &FileIndexService::indexChanged, this, [this]() {
            if (activeSection_ == QStringLiteral("downloads") ||
                activeSection_ == QStringLiteral("videos") ||
                activeSection_ == QStringLiteral("music") ||
                activeSection_ == QStringLiteral("documents") ||
                activeSection_ == QStringLiteral("pictures")) {
                loadDirectory(currentPath_);
                emit stateChanged();
            }
        });
    }
    selectSection(QStringLiteral("home"));
}

void FilesController::setHomeRootForTesting(const QString& rootDir) {
    homeRootOverride_ = rootDir;
    if (fileIndex_) {
        fileIndex_->setHomeRootForTesting(rootDir);
    }
    backHistory_.clear();
    forwardHistory_.clear();
    selectedPaths_.clear();
    selectSection(QStringLiteral("home"));
}

bool FilesController::canGoUp() const {
    if (activeSection_ == QStringLiteral("storage") || currentPath_.isEmpty()) {
        return false;
    }
    QDir dir(currentPath_);
    return !dir.isRoot();
}

void FilesController::setSearchQuery(const QString& query) {
    if (searchQuery_ == query) {
        return;
    }
    searchQuery_ = query;
    rebuildFilteredEntries();
    emit stateChanged();
}

void FilesController::setSortField(const QString& field) {
    if (sortField_ == field) {
        return;
    }
    sortField_ = field;
    rebuildFilteredEntries();
    emit stateChanged();
}

void FilesController::setSortAscending(bool asc) {
    if (sortAscending_ == asc) {
        return;
    }
    sortAscending_ = asc;
    rebuildFilteredEntries();
    emit stateChanged();
}

void FilesController::setViewMode(const QString& mode) {
    if (viewMode_ == mode || (mode != QStringLiteral("list") && mode != QStringLiteral("grid"))) {
        return;
    }
    viewMode_ = mode;
    emit stateChanged();
}

QVariantList FilesController::quickLocations() const {
    const QList<QPair<QString, QString>> defs = {
        {QStringLiteral("desktop"), QStringLiteral("Desktop")},
        {QStringLiteral("documents"), QStringLiteral("Documents")},
        {QStringLiteral("downloads"), QStringLiteral("Downloads")},
        {QStringLiteral("pictures"), QStringLiteral("Pictures")},
        {QStringLiteral("music"), QStringLiteral("Music")},
        {QStringLiteral("videos"), QStringLiteral("Videos")}
    };

    QVariantList list;
    for (const auto& def : defs) {
        const QString path = resolveSectionPath(def.first);
        QVariantMap item;
        item.insert(QStringLiteral("id"), def.first);
        item.insert(QStringLiteral("name"), def.second);
        item.insert(QStringLiteral("path"), path);
        item.insert(QStringLiteral("exists"), QDir(path).exists());
        list.append(item);
    }
    return list;
}

QString FilesController::trashFilesDir() const {
    const QString home = homeRootOverride_.isEmpty() ? QDir::homePath() : homeRootOverride_;
    return home + QStringLiteral("/.local/share/Trash/files");
}

QString FilesController::trashInfoDir() const {
    const QString home = homeRootOverride_.isEmpty() ? QDir::homePath() : homeRootOverride_;
    return home + QStringLiteral("/.local/share/Trash/info");
}

QString FilesController::resolveSectionPath(const QString& sectionId) const {
    const QString home = homeRootOverride_.isEmpty() ? QDir::homePath() : homeRootOverride_;
    if (!homeRootOverride_.isEmpty()) {
        if (sectionId == QStringLiteral("home")) return home;
        if (sectionId == QStringLiteral("trash")) return trashFilesDir();
        return home + QStringLiteral("/") + titleForSection(sectionId);
    }

    if (sectionId == QStringLiteral("desktop")) {
        QString p = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
        return p.isEmpty() ? (home + QStringLiteral("/Desktop")) : p;
    }
    if (sectionId == QStringLiteral("documents")) {
        QString p = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
        return p.isEmpty() ? (home + QStringLiteral("/Documents")) : p;
    }
    if (sectionId == QStringLiteral("downloads")) {
        QString p = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
        return p.isEmpty() ? (home + QStringLiteral("/Downloads")) : p;
    }
    if (sectionId == QStringLiteral("pictures")) {
        QString p = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
        return p.isEmpty() ? (home + QStringLiteral("/Pictures")) : p;
    }
    if (sectionId == QStringLiteral("music")) {
        QString p = QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
        return p.isEmpty() ? (home + QStringLiteral("/Music")) : p;
    }
    if (sectionId == QStringLiteral("videos")) {
        QString p = QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
        return p.isEmpty() ? (home + QStringLiteral("/Videos")) : p;
    }
    if (sectionId == QStringLiteral("trash")) {
        return trashFilesDir();
    }
    return home;
}

QString FilesController::titleForSection(const QString& sectionId) const {
    if (sectionId == QStringLiteral("home")) return QStringLiteral("Home");
    if (sectionId == QStringLiteral("desktop")) return QStringLiteral("Desktop");
    if (sectionId == QStringLiteral("documents")) return QStringLiteral("Documents");
    if (sectionId == QStringLiteral("downloads")) return QStringLiteral("Downloads");
    if (sectionId == QStringLiteral("pictures")) return QStringLiteral("Pictures");
    if (sectionId == QStringLiteral("music")) return QStringLiteral("Music");
    if (sectionId == QStringLiteral("videos")) return QStringLiteral("Videos");
    if (sectionId == QStringLiteral("trash")) return QStringLiteral("Trash");
    if (sectionId == QStringLiteral("storage")) return QStringLiteral("Storage & Devices");
    return QStringLiteral("File Manager");
}

FilesController::NavState FilesController::currentNavState() const {
    return {activeSection_, currentPath_};
}

void FilesController::applyNavState(const NavState& state) {
    activeSection_ = state.section;
    sectionTitle_ = titleForSection(state.section);
    directoryMissing_ = false;
    allEntries_.clear();
    filteredEntries_.clear();
    selectedPaths_.clear();
    emit selectionChanged();

    if (state.section == QStringLiteral("storage")) {
        currentPath_.clear();
        if (storageMonitor_) {
            storageMonitor_->refresh();
        }
    } else {
        if (state.section == QStringLiteral("trash")) {
            QDir().mkpath(trashFilesDir());
            QDir().mkpath(trashInfoDir());
        }
        loadDirectory(state.path);
        if (state.section == QStringLiteral("browse")) {
            QFileInfo fi(state.path);
            sectionTitle_ = fi.fileName().isEmpty() ? fi.absoluteFilePath() : fi.fileName();
        }
    }
    emit stateChanged();
}

void FilesController::selectSection(const QString& sectionId) {
    clearFeedback();
    if (!currentPath_.isEmpty() || activeSection_ != sectionId) {
        if (backHistory_.isEmpty() || backHistory_.last().section != activeSection_ ||
            backHistory_.last().path != currentPath_) {
            if (!activeSection_.isEmpty() && (!currentPath_.isEmpty() || activeSection_ == QStringLiteral("storage"))) {
                backHistory_.append(currentNavState());
            }
        }
        forwardHistory_.clear();
    }

    const QString targetPath = (sectionId == QStringLiteral("storage")) ? QString() : resolveSectionPath(sectionId);
    applyNavState({sectionId, targetPath});
}

void FilesController::openPath(const QString& path) {
    clearFeedback();
    const QString trimmed = path.trimmed();
    if (trimmed.isEmpty()) {
        return;
    }

    QFileInfo fi(trimmed);
    if (!fi.exists()) {
        setError(QStringLiteral("Path does not exist: %1").arg(trimmed));
        return;
    }
    if (!fi.isDir()) {
        openFile(fi.absoluteFilePath());
        return;
    }
    if (!fi.isReadable()) {
        setError(QStringLiteral("Permission denied: cannot open %1").arg(trimmed));
        return;
    }

    if (!currentPath_.isEmpty() || activeSection_ == QStringLiteral("storage")) {
        backHistory_.append(currentNavState());
        forwardHistory_.clear();
    }

    const QString absPath = fi.absoluteFilePath();
    QString nextSection = QStringLiteral("browse");
    if (absPath == trashFilesDir()) {
        nextSection = QStringLiteral("trash");
    } else if (absPath == resolveSectionPath(QStringLiteral("home"))) {
        nextSection = QStringLiteral("home");
    }

    applyNavState({nextSection, absPath});
}

void FilesController::goBack() {
    clearFeedback();
    if (backHistory_.isEmpty()) {
        return;
    }
    forwardHistory_.append(currentNavState());
    const NavState prev = backHistory_.takeLast();
    applyNavState(prev);
}

void FilesController::goForward() {
    clearFeedback();
    if (forwardHistory_.isEmpty()) {
        return;
    }
    backHistory_.append(currentNavState());
    const NavState next = forwardHistory_.takeLast();
    applyNavState(next);
}

void FilesController::goUp() {
    if (!canGoUp()) {
        return;
    }
    QDir dir(currentPath_);
    if (dir.cdUp()) {
        openPath(dir.absolutePath());
    }
}

void FilesController::refresh() {
    if (activeSection_ == QStringLiteral("storage")) {
        if (storageMonitor_) {
            storageMonitor_->refresh();
        }
        emit stateChanged();
        return;
    }
    loadDirectory(currentPath_);
    emit stateChanged();
}

void FilesController::selectSingle(const QString& path) {
    selectedPaths_.clear();
    if (!path.isEmpty()) {
        selectedPaths_.append(path);
    }
    emit selectionChanged();
}

void FilesController::toggleSelection(const QString& path) {
    if (path.isEmpty()) {
        return;
    }
    if (selectedPaths_.contains(path)) {
        selectedPaths_.removeAll(path);
    } else {
        selectedPaths_.append(path);
    }
    emit selectionChanged();
}

void FilesController::selectRangeTo(const QString& path) {
    if (selectedPaths_.isEmpty()) {
        selectSingle(path);
        return;
    }
    const QString anchor = selectedPaths_.first();
    int idxA = -1;
    int idxB = -1;
    for (int i = 0; i < filteredEntries_.size(); ++i) {
        const QString p = filteredEntries_[i].toMap().value(QStringLiteral("path")).toString();
        if (p == anchor) idxA = i;
        if (p == path) idxB = i;
    }
    if (idxA < 0 || idxB < 0) {
        selectSingle(path);
        return;
    }
    const int lo = std::min(idxA, idxB);
    const int hi = std::max(idxA, idxB);
    selectedPaths_.clear();
    for (int i = lo; i <= hi; ++i) {
        selectedPaths_.append(filteredEntries_[i].toMap().value(QStringLiteral("path")).toString());
    }
    emit selectionChanged();
}

void FilesController::clearSelection() {
    if (!selectedPaths_.isEmpty()) {
        selectedPaths_.clear();
        emit selectionChanged();
    }
}

void FilesController::selectAll() {
    selectedPaths_.clear();
    for (const QVariant& v : filteredEntries_) {
        selectedPaths_.append(v.toMap().value(QStringLiteral("path")).toString());
    }
    emit selectionChanged();
}

bool FilesController::createFolder(const QString& name) {
    clearFeedback();
    if (currentPath_.isEmpty() || activeSection_ == QStringLiteral("storage")) {
        setError(QStringLiteral("Open a folder before creating a new folder."));
        return false;
    }
    const QString cleanName = name.trimmed();
    if (cleanName.isEmpty() || cleanName.contains('/')) {
        setError(QStringLiteral("Invalid folder name."));
        return false;
    }
    QDir dir(currentPath_);
    if (dir.exists(cleanName)) {
        setError(QStringLiteral("A file or folder named '%1' already exists.").arg(cleanName));
        return false;
    }
    if (!dir.mkdir(cleanName)) {
        setError(QStringLiteral("Permission denied: unable to create folder '%1'.").arg(cleanName));
        return false;
    }
    setStatus(QStringLiteral("Created folder '%1'.").arg(cleanName));
    refresh();
    return true;
}

bool FilesController::renameItem(const QString& path, const QString& newName) {
    clearFeedback();
    const QString cleanName = newName.trimmed();
    if (cleanName.isEmpty() || cleanName.contains('/')) {
        setError(QStringLiteral("Invalid name."));
        return false;
    }
    QFileInfo fi(path);
    if (!fi.exists()) {
        setError(QStringLiteral("Item no longer exists."));
        return false;
    }
    const QString targetPath = fi.dir().filePath(cleanName);
    if (QFileInfo::exists(targetPath)) {
        setError(QStringLiteral("'%1' already exists.").arg(cleanName));
        return false;
    }
    if (!QFile::rename(fi.absoluteFilePath(), targetPath)) {
        setError(QStringLiteral("Unable to rename '%1' (check permissions).").arg(fi.fileName()));
        return false;
    }
    selectedPaths_.removeAll(path);
    selectedPaths_.append(targetPath);
    emit selectionChanged();
    setStatus(QStringLiteral("Renamed to '%1'.").arg(cleanName));
    refresh();
    return true;
}

void FilesController::copyItems(const QStringList& paths) {
    clipboardPaths_ = paths;
    clipboardIsCut_ = false;
    emit clipboardChanged();
    setStatus(QStringLiteral("Copied %1 item(s).").arg(paths.size()));
}

void FilesController::cutItems(const QStringList& paths) {
    clipboardPaths_ = paths;
    clipboardIsCut_ = true;
    emit clipboardChanged();
    setStatus(QStringLiteral("Cut %1 item(s).").arg(paths.size()));
}

bool FilesController::pasteItems() {
    clearFeedback();
    if (clipboardPaths_.isEmpty() || currentPath_.isEmpty() || activeSection_ == QStringLiteral("storage")) {
        return false;
    }
    if (clipboardIsCut_) {
        const bool ok = moveItems(clipboardPaths_, currentPath_);
        if (ok) {
            clipboardPaths_.clear();
            clipboardIsCut_ = false;
            emit clipboardChanged();
        }
        return ok;
    }

    int count = 0;
    for (const QString& src : clipboardPaths_) {
        QFileInfo fi(src);
        if (!fi.exists()) {
            continue;
        }
        const QString dst = uniqueDestPath(currentPath_, fi.fileName());
        QString err;
        if (!copyRecursive(src, dst, &err)) {
            setError(err);
            refresh();
            return false;
        }
        ++count;
    }
    setStatus(QStringLiteral("Pasted %1 item(s).").arg(count));
    refresh();
    return count > 0;
}

bool FilesController::moveItems(const QStringList& paths, const QString& targetDir) {
    clearFeedback();
    QFileInfo dstInfo(targetDir);
    if (!dstInfo.exists() || !dstInfo.isDir() || !dstInfo.isWritable()) {
        setError(QStringLiteral("Destination folder is not writable: %1").arg(targetDir));
        return false;
    }

    int moved = 0;
    for (const QString& src : paths) {
        QFileInfo fi(src);
        if (!fi.exists()) {
            continue;
        }
        const QString absSrc = fi.absoluteFilePath();
        const QString absTarget = dstInfo.absoluteFilePath();
        if (absSrc == absTarget || absTarget.startsWith(absSrc + QStringLiteral("/"))) {
            setError(QStringLiteral("Cannot move a folder into itself."));
            return false;
        }
        if (fi.absolutePath() == absTarget) {
            continue;
        }

        const QString dst = uniqueDestPath(absTarget, fi.fileName());
        if (!QFile::rename(absSrc, dst)) {
            QString err;
            if (!copyRecursive(absSrc, dst, &err) || !removeRecursive(absSrc, &err)) {
                setError(err.isEmpty() ? QStringLiteral("Failed to move '%1'.").arg(fi.fileName()) : err);
                refresh();
                return false;
            }
        }
        ++moved;
    }

    selectedPaths_.clear();
    emit selectionChanged();
    if (moved > 0) {
        setStatus(QStringLiteral("Moved %1 item(s).").arg(moved));
    }
    refresh();
    return true;
}

bool FilesController::deleteItems(const QStringList& paths) {
    clearFeedback();
    if (paths.isEmpty()) {
        return false;
    }

    if (isTrash()) {
        int removed = 0;
        for (const QString& p : paths) {
            QString err;
            if (!removeRecursive(p, &err)) {
                setError(err);
                refresh();
                return false;
            }
            const QString infoPath = QDir(trashInfoDir()).filePath(QFileInfo(p).fileName() + QStringLiteral(".trashinfo"));
            QFile::remove(infoPath);
            ++removed;
        }
        selectedPaths_.clear();
        emit selectionChanged();
        setStatus(QStringLiteral("Permanently deleted %1 item(s).").arg(removed));
        refresh();
        return true;
    }

    QDir().mkpath(trashFilesDir());
    QDir().mkpath(trashInfoDir());
    int trashed = 0;
    for (const QString& p : paths) {
        QFileInfo fi(p);
        if (!fi.exists()) {
            continue;
        }
        const QString dst = uniqueDestPath(trashFilesDir(), fi.fileName());
        const QString trashName = QFileInfo(dst).fileName();
        if (!QFile::rename(fi.absoluteFilePath(), dst)) {
            QString err;
            if (!copyRecursive(fi.absoluteFilePath(), dst, &err) ||
                !removeRecursive(fi.absoluteFilePath(), &err)) {
                setError(err.isEmpty() ? QStringLiteral("Unable to move '%1' to Trash.").arg(fi.fileName()) : err);
                refresh();
                return false;
            }
        }
        QFile infoFile(QDir(trashInfoDir()).filePath(trashName + QStringLiteral(".trashinfo")));
        if (infoFile.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate)) {
            QTextStream out(&infoFile);
            out << "[Trash Info]\n";
            out << "Path=" << fi.absoluteFilePath() << "\n";
            out << "DeletionDate=" << QDateTime::currentDateTime().toString(Qt::ISODate) << "\n";
        }
        ++trashed;
    }
    selectedPaths_.clear();
    emit selectionChanged();
    setStatus(QStringLiteral("Moved %1 item(s) to Trash.").arg(trashed));
    refresh();
    return trashed > 0;
}

bool FilesController::restoreFromTrash(const QStringList& paths) {
    clearFeedback();
    int restored = 0;
    for (const QString& p : paths) {
        const QString trashName = QFileInfo(p).fileName();
        const QString infoPath = QDir(trashInfoDir()).filePath(trashName + QStringLiteral(".trashinfo"));
        QString origPath;
        QFile infoFile(infoPath);
        if (infoFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
            QTextStream in(&infoFile);
            while (!in.atEnd()) {
                const QString line = in.readLine().trimmed();
                if (line.startsWith(QStringLiteral("Path="))) {
                    origPath = line.mid(5).trimmed();
                }
            }
        }
        if (origPath.isEmpty()) {
            origPath = QDir(resolveSectionPath(QStringLiteral("home"))).filePath(trashName);
        }
        const QString parentDir = QFileInfo(origPath).absolutePath();
        QDir().mkpath(parentDir);
        const QString finalDst = uniqueDestPath(parentDir, QFileInfo(origPath).fileName());
        if (!QFile::rename(p, finalDst)) {
            setError(QStringLiteral("Failed to restore '%1'.").arg(trashName));
            refresh();
            return false;
        }
        QFile::remove(infoPath);
        ++restored;
    }
    selectedPaths_.clear();
    emit selectionChanged();
    setStatus(QStringLiteral("Restored %1 item(s).").arg(restored));
    refresh();
    return restored > 0;
}

bool FilesController::emptyTrash() {
    clearFeedback();
    QDir dir(trashFilesDir());
    const QFileInfoList items = dir.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden);
    QStringList paths;
    for (const QFileInfo& fi : items) {
        paths.append(fi.absoluteFilePath());
    }
    QDir infoDir(trashInfoDir());
    for (const QString& f : infoDir.entryList(QDir::Files)) {
        infoDir.remove(f);
    }
    if (paths.isEmpty()) {
        setStatus(QStringLiteral("Trash is already empty."));
        return true;
    }
    return deleteItems(paths);
}

QVariantMap FilesController::getProperties(const QString& path) const {
    QVariantMap props;
    QFileInfo fi(path);
    if (!fi.exists()) {
        return props;
    }
    qint64 totalSize = fi.size();
    int childCount = 0;
    if (fi.isDir()) {
        QDir dir(fi.absoluteFilePath());
        childCount = dir.entryList(QDir::AllEntries | QDir::NoDotAndDotDot).size();
    }
    props.insert(QStringLiteral("name"), fi.fileName().isEmpty() ? fi.absoluteFilePath() : fi.fileName());
    props.insert(QStringLiteral("path"), fi.absoluteFilePath());
    props.insert(QStringLiteral("isDir"), fi.isDir());
    props.insert(QStringLiteral("fileType"), classifyFileType(fi));
    props.insert(QStringLiteral("sizeText"), fi.isDir()
                                                 ? QStringLiteral("%1 items").arg(childCount)
                                                 : QStringLiteral("%1 (%2 bytes)").arg(formatFileSize(totalSize)).arg(totalSize));
    props.insert(QStringLiteral("permissions"), formatPermissions(fi));
    props.insert(QStringLiteral("owner"), fi.owner().isEmpty() ? QString::number(fi.ownerId()) : fi.owner());
    props.insert(QStringLiteral("modified"), fi.lastModified().toString(QStringLiteral("MMM d, yyyy  h:mm AP")));
    return props;
}

bool FilesController::openFile(const QString& path) {
    clearFeedback();
    QFileInfo fi(path);
    if (!fi.exists()) {
        setError(QStringLiteral("File does not exist."));
        return false;
    }
    if (fi.isDir()) {
        openPath(fi.absoluteFilePath());
        return true;
    }
    if (os::photos::PhotoDecoder::isKnownImageFile(fi.absoluteFilePath())) {
        emit openImageRequested(fi.absoluteFilePath());
        return true;
    }
    if (QDesktopServices::openUrl(QUrl::fromLocalFile(fi.absoluteFilePath()))) {
        return true;
    }
    if (QProcess::startDetached(QStringLiteral("xdg-open"), QStringList{fi.absoluteFilePath()})) {
        return true;
    }
    setError(QStringLiteral("No default application available to open '%1'.").arg(fi.fileName()));
    return false;
}

bool FilesController::openWith(const QString& path, const QString& command) {
    clearFeedback();
    const QString cmd = command.trimmed();
    if (cmd.isEmpty()) {
        return false;
    }
    QStringList parts = QProcess::splitCommand(cmd);
    if (parts.isEmpty()) {
        return false;
    }
    const QString program = parts.takeFirst();
    parts.append(path);
    if (!QProcess::startDetached(program, parts)) {
        setError(QStringLiteral("Failed to launch '%1'.").arg(program));
        return false;
    }
    return true;
}

void FilesController::clearFeedback() {
    if (!errorMessage_.isEmpty() || !statusMessage_.isEmpty()) {
        errorMessage_.clear();
        statusMessage_.clear();
        emit feedbackChanged();
    }
}

void FilesController::setError(const QString& msg) {
    errorMessage_ = msg;
    statusMessage_.clear();
    emit feedbackChanged();
}

void FilesController::setStatus(const QString& msg) {
    statusMessage_ = msg;
    errorMessage_.clear();
    emit feedbackChanged();
}

QString FilesController::classifyFileType(const QFileInfo& fi) {
    if (fi.isDir()) return QStringLiteral("folder");
    const QString ext = fi.suffix().toLower();
    static const QSet<QString> images = {"png", "jpg", "jpeg", "gif", "bmp", "webp", "svg", "ico"};
    static const QSet<QString> audio = {"mp3", "wav", "ogg", "flac", "aac", "m4a"};
    static const QSet<QString> video = {"mp4", "mkv", "avi", "mov", "webm"};
    static const QSet<QString> docs = {"txt", "md", "pdf", "doc", "docx", "odt", "rtf", "csv", "log"};
    static const QSet<QString> archives = {"zip", "tar", "gz", "bz2", "xz", "7z", "rar", "deb"};
    static const QSet<QString> code = {"cpp", "hpp", "c", "h", "qml", "js", "ts", "py", "sh", "json", "xml", "yaml", "yml", "cmake"};
    if (images.contains(ext)) return QStringLiteral("image");
    if (audio.contains(ext)) return QStringLiteral("audio");
    if (video.contains(ext)) return QStringLiteral("video");
    if (docs.contains(ext)) return QStringLiteral("document");
    if (archives.contains(ext)) return QStringLiteral("archive");
    if (code.contains(ext)) return QStringLiteral("code");
    if (fi.isExecutable()) return QStringLiteral("executable");
    return QStringLiteral("file");
}

QString FilesController::uniqueDestPath(const QString& destDir, const QString& fileName) {
    QDir dir(destDir);
    QString candidate = dir.filePath(fileName);
    if (!QFileInfo::exists(candidate)) {
        return candidate;
    }
    QFileInfo fi(fileName);
    const QString base = fi.completeBaseName();
    const QString suffix = fi.suffix().isEmpty() ? QString() : (QStringLiteral(".") + fi.suffix());
    for (int i = 1; i < 1000; ++i) {
        const QString alt = i == 1
                                ? QStringLiteral("%1 (copy)%2").arg(base, suffix)
                                : QStringLiteral("%1 (copy %2)%3").arg(base).arg(i).arg(suffix);
        candidate = dir.filePath(alt);
        if (!QFileInfo::exists(candidate)) {
            return candidate;
        }
    }
    return candidate;
}

bool FilesController::copyRecursive(const QString& src, const QString& dst, QString* outError) {
    QFileInfo srcInfo(src);
    if (srcInfo.isDir()) {
        if (!QDir().mkpath(dst)) {
            if (outError) *outError = QStringLiteral("Permission denied creating '%1'.").arg(dst);
            return false;
        }
        QDir srcDir(src);
        for (const QFileInfo& child : srcDir.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden)) {
            if (!copyRecursive(child.absoluteFilePath(), QDir(dst).filePath(child.fileName()), outError)) {
                return false;
            }
        }
        return true;
    }
    if (!QFile::copy(src, dst)) {
        if (outError) *outError = QStringLiteral("Failed to copy '%1' (check permissions).").arg(srcInfo.fileName());
        return false;
    }
    return true;
}

bool FilesController::removeRecursive(const QString& path, QString* outError) {
    QFileInfo fi(path);
    if (fi.isDir() && !fi.isSymLink()) {
        QDir dir(path);
        if (!dir.removeRecursively()) {
            if (outError) *outError = QStringLiteral("Permission denied deleting '%1'.").arg(fi.fileName());
            return false;
        }
        return true;
    }
    if (!QFile::remove(path)) {
        if (outError) *outError = QStringLiteral("Permission denied deleting '%1'.").arg(fi.fileName());
        return false;
    }
    return true;
}

void FilesController::loadDirectory(const QString& path) {
    currentPath_ = path;
    allEntries_.clear();
    filteredEntries_.clear();

    const bool isSmartCategory =
        fileIndex_ &&
        (activeSection_ == QStringLiteral("downloads") ||
         activeSection_ == QStringLiteral("videos") ||
         activeSection_ == QStringLiteral("music") ||
         activeSection_ == QStringLiteral("documents") ||
         activeSection_ == QStringLiteral("pictures")) &&
        path == resolveSectionPath(activeSection_);

    if (isSmartCategory) {
        directoryMissing_ = false;
        const QVariantList indexed = fileIndex_->entriesForCategory(activeSection_);
        for (const QVariant& v : indexed) {
            QVariantMap item = v.toMap();
            const QFileInfo fi(item.value(QStringLiteral("path")).toString());
            item.insert(QStringLiteral("fileType"), classifyFileType(fi));
            allEntries_.append(item);
        }
        rebuildFilteredEntries();
        return;
    }

    QDir dir(path);
    if (!dir.exists()) {
        directoryMissing_ = true;
        return;
    }
    if (!QFileInfo(path).isReadable()) {
        directoryMissing_ = false;
        setError(QStringLiteral("Permission denied reading '%1'.").arg(path));
        return;
    }
    directoryMissing_ = false;

    const QFileInfoList infoList = dir.entryInfoList(
        QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot,
        QDir::DirsFirst | QDir::IgnoreCase | QDir::Name);

    for (const QFileInfo& fi : infoList) {
        QVariantMap item;
        item.insert(QStringLiteral("name"), fi.fileName());
        item.insert(QStringLiteral("path"), fi.absoluteFilePath());
        item.insert(QStringLiteral("isDir"), fi.isDir());
        item.insert(QStringLiteral("fileType"), classifyFileType(fi));
        item.insert(QStringLiteral("sizeBytes"), fi.isDir() ? qint64(-1) : fi.size());
        item.insert(QStringLiteral("sizeText"), fi.isDir() ? QStringLiteral("Folder") : formatFileSize(fi.size()));
        item.insert(QStringLiteral("modifiedMs"), fi.lastModified().toMSecsSinceEpoch());
        item.insert(QStringLiteral("modifiedText"), fi.lastModified().toString(QStringLiteral("MMM d, yyyy")));
        allEntries_.append(item);
    }

    rebuildFilteredEntries();
}

void FilesController::rebuildFilteredEntries() {
    QList<QVariantMap> list;
    const QString q = searchQuery_.trimmed();

    for (const QVariant& v : allEntries_) {
        const QVariantMap m = v.toMap();
        if (!q.isEmpty() && !m.value(QStringLiteral("name")).toString().contains(q, Qt::CaseInsensitive)) {
            continue;
        }
        list.append(m);
    }

    std::sort(list.begin(), list.end(), [this](const QVariantMap& a, const QVariantMap& b) {
        const bool aDir = a.value(QStringLiteral("isDir")).toBool();
        const bool bDir = b.value(QStringLiteral("isDir")).toBool();
        if (aDir != bDir) {
            return aDir;
        }

        int cmp = 0;
        if (sortField_ == QStringLiteral("size")) {
            const qint64 sa = a.value(QStringLiteral("sizeBytes")).toLongLong();
            const qint64 sb = b.value(QStringLiteral("sizeBytes")).toLongLong();
            cmp = (sa < sb) ? -1 : (sa > sb ? 1 : 0);
        } else if (sortField_ == QStringLiteral("date")) {
            const qint64 da = a.value(QStringLiteral("modifiedMs")).toLongLong();
            const qint64 db = b.value(QStringLiteral("modifiedMs")).toLongLong();
            cmp = (da < db) ? -1 : (da > db ? 1 : 0);
        } else if (sortField_ == QStringLiteral("type")) {
            cmp = QString::compare(a.value(QStringLiteral("fileType")).toString(),
                                   b.value(QStringLiteral("fileType")).toString(),
                                   Qt::CaseInsensitive);
        }
        if (cmp == 0) {
            cmp = QString::compare(a.value(QStringLiteral("name")).toString(),
                                   b.value(QStringLiteral("name")).toString(),
                                   Qt::CaseInsensitive);
        }
        return sortAscending_ ? (cmp < 0) : (cmp > 0);
    });

    filteredEntries_.clear();
    for (const auto& m : list) {
        filteredEntries_.append(m);
    }
}

} // namespace os::shell
