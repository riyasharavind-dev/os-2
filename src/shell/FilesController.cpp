#include "FilesController.hpp"
#include "StorageMonitor.hpp"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>
#include <QVariantMap>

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

} // namespace

FilesController::FilesController(StorageMonitor* storageMonitor, QObject* parent)
    : QObject(parent),
      storageMonitor_(storageMonitor) {
    selectSection(QStringLiteral("home"));
}

bool FilesController::canGoUp() const {
    if (activeSection_ == QStringLiteral("home") ||
        activeSection_ == QStringLiteral("storage") ||
        currentPath_.isEmpty()) {
        return false;
    }
    QDir dir(currentPath_);
    return !dir.isRoot();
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

QString FilesController::resolveSectionPath(const QString& sectionId) const {
    const QString home = QDir::homePath();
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
    if (sectionId == QStringLiteral("storage")) return QStringLiteral("Storage & Devices");
    return QStringLiteral("Files");
}

void FilesController::selectSection(const QString& sectionId) {
    if (!currentPath_.isEmpty()) {
        history_.append(activeSection_ + QStringLiteral("|") + currentPath_);
    } else if (activeSection_ != sectionId) {
        history_.append(activeSection_ + QStringLiteral("|"));
    }

    activeSection_ = sectionId;
    sectionTitle_ = titleForSection(sectionId);
    directoryMissing_ = false;
    entries_.clear();

    if (sectionId == QStringLiteral("home")) {
        currentPath_ = QDir::homePath();
        emit stateChanged();
        return;
    }

    if (sectionId == QStringLiteral("storage")) {
        currentPath_.clear();
        if (storageMonitor_) {
            storageMonitor_->refresh();
        }
        emit stateChanged();
        return;
    }

    loadDirectory(resolveSectionPath(sectionId));
    emit stateChanged();
}

void FilesController::openPath(const QString& path) {
    QFileInfo fi(path);
    if (!fi.exists() || !fi.isDir()) {
        return;
    }
    if (!currentPath_.isEmpty()) {
        history_.append(activeSection_ + QStringLiteral("|") + currentPath_);
    } else {
        history_.append(activeSection_ + QStringLiteral("|"));
    }

    if (activeSection_ == QStringLiteral("home") || activeSection_ == QStringLiteral("storage")) {
        activeSection_ = QStringLiteral("browse");
    }
    sectionTitle_ = fi.fileName().isEmpty() ? fi.absoluteFilePath() : fi.fileName();
    loadDirectory(fi.absoluteFilePath());
    emit stateChanged();
}

void FilesController::goBack() {
    if (history_.isEmpty()) {
        return;
    }
    const QString prev = history_.takeLast();
    const int sep = prev.indexOf('|');
    const QString prevSection = prev.left(sep);
    const QString prevPath = prev.mid(sep + 1);

    activeSection_ = prevSection;
    sectionTitle_ = titleForSection(prevSection);
    directoryMissing_ = false;
    entries_.clear();

    if (prevSection == QStringLiteral("home")) {
        currentPath_ = QDir::homePath();
    } else if (prevSection == QStringLiteral("storage")) {
        currentPath_.clear();
        if (storageMonitor_) {
            storageMonitor_->refresh();
        }
    } else {
        loadDirectory(prevPath);
        if (prevSection == QStringLiteral("browse")) {
            QFileInfo fi(prevPath);
            sectionTitle_ = fi.fileName().isEmpty() ? fi.absoluteFilePath() : fi.fileName();
        }
    }
    emit stateChanged();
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
    if (activeSection_ == QStringLiteral("home")) {
        if (storageMonitor_) {
            storageMonitor_->refresh();
        }
        emit stateChanged();
        return;
    }
    loadDirectory(currentPath_);
    emit stateChanged();
}

void FilesController::loadDirectory(const QString& path) {
    currentPath_ = path;
    entries_.clear();

    QDir dir(path);
    if (!dir.exists()) {
        directoryMissing_ = true;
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
        item.insert(QStringLiteral("sizeText"), fi.isDir() ? QStringLiteral("Folder") : formatFileSize(fi.size()));
        item.insert(QStringLiteral("modifiedText"),
                    fi.lastModified().toString(QStringLiteral("MMM d, yyyy")));
        entries_.append(item);
    }
}

} // namespace os::shell
