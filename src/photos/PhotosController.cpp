#include "PhotosController.hpp"
#include "PhotoDecoder.hpp"
#include "PhotoIndexService.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QUrl>

#include <algorithm>

namespace os::photos {

PhotosController::PhotosController(PhotoIndexService* indexService,
                                   PhotoThumbnailProvider* thumbProvider,
                                   QObject* parent)
    : QObject(parent),
      indexService_(indexService),
      thumbProvider_(thumbProvider) {
    slideshowTimer_.setInterval(3500);
    connect(&slideshowTimer_, &QTimer::timeout, this, &PhotosController::nextImage);

    if (indexService_) {
        connect(indexService_, &PhotoIndexService::indexChanged, this, [this]() {
            rebuildDisplayedPhotos();
            if (viewerOpen_ && !currentPath_.isEmpty()) {
                for (int i = 0; i < displayedPhotos_.size(); ++i) {
                    if (displayedPhotos_.at(i).toMap().value(QStringLiteral("filePath")).toString() == currentPath_) {
                        currentIndex_ = i;
                        emit viewerChanged();
                        break;
                    }
                }
            }
        });
    }
    rebuildDisplayedPhotos();
}

void PhotosController::setSection(const QString& section) {
    const QString norm = section.trimmed().toLower();
    if (norm != QStringLiteral("photos") &&
        norm != QStringLiteral("albums") &&
        norm != QStringLiteral("recent") &&
        norm != QStringLiteral("favourites")) {
        return;
    }
    section_ = norm;
    if (section_ != QStringLiteral("albums")) {
        selectedAlbumPath_.clear();
    }
    viewerOpen_ = false;
    slideshowActive_ = false;
    slideshowTimer_.stop();
    rebuildDisplayedPhotos();
    emit viewerChanged();
}

QString PhotosController::selectedAlbumName() const {
    if (selectedAlbumPath_.isEmpty()) {
        return {};
    }
    const QString name = QFileInfo(selectedAlbumPath_).fileName();
    return name.isEmpty() ? selectedAlbumPath_ : name;
}

void PhotosController::setSearchQuery(const QString& query) {
    if (searchQuery_ == query) {
        return;
    }
    searchQuery_ = query;
    rebuildDisplayedPhotos();
}

QString PhotosController::currentFileName() const {
    return currentPath_.isEmpty() ? QString() : QFileInfo(currentPath_).fileName();
}

QString PhotosController::currentUrl() const {
    if (currentPath_.isEmpty() || !imageError_.isEmpty()) {
        return {};
    }
    return QUrl::fromLocalFile(currentPath_).toString();
}

bool PhotosController::currentFavourite() const {
    return (indexService_ && !currentPath_.isEmpty()) ? indexService_->isFavourite(currentPath_) : false;
}

void PhotosController::setZoomLevel(double zoom) {
    const double clamped = std::clamp(zoom, 0.1, 8.0);
    zoomLevel_ = clamped;
    fitToWindow_ = false;
    emit transformChanged();
}

void PhotosController::setFullscreen(bool fs) {
    if (fullscreen_ == fs) {
        return;
    }
    fullscreen_ = fs;
    emit transformChanged();
}

QVariantList PhotosController::formatReport() const {
    return PhotoDecoder::formatAvailabilityReport();
}

void PhotosController::rebuildDisplayedPhotos() {
    if (indexService_) {
        displayedPhotos_ = indexService_->filterPhotos(section_, selectedAlbumPath_, searchQuery_);
    } else {
        displayedPhotos_.clear();
    }
    emit viewChanged();
}

void PhotosController::openGalleryHome() {
    viewerOpen_ = false;
    fullscreen_ = false;
    slideshowActive_ = false;
    slideshowTimer_.stop();
    section_ = QStringLiteral("photos");
    selectedAlbumPath_.clear();
    clearFeedback();
    if (indexService_) {
        indexService_->scanAsync();
    }
    rebuildDisplayedPhotos();
    emit viewerChanged();
    emit transformChanged();
}

bool PhotosController::openFile(const QString& path) {
    clearFeedback();
    const QFileInfo fi(path.trimmed());
    if (!fi.exists() || !fi.isFile()) {
        setError(QStringLiteral("Image file does not exist."));
        return false;
    }
    const QString abs = fi.absoluteFilePath();

    // Ensure containing folder is visible in index and find index if present
    if (indexService_) {
        const QString folder = fi.absolutePath();
        section_ = QStringLiteral("albums");
        selectedAlbumPath_ = folder;
        if (!indexService_->photos().isEmpty()) {
            rebuildDisplayedPhotos();
        }
        for (int i = 0; i < displayedPhotos_.size(); ++i) {
            if (displayedPhotos_.at(i).toMap().value(QStringLiteral("filePath")).toString() == abs) {
                loadCurrentImageAt(i);
                return true;
            }
        }
        // Build transient folder list for sibling navigation even outside default roots
        QDir dir(folder);
        QVariantList folderItems;
        for (const QFileInfo& sib : dir.entryInfoList(QDir::Files | QDir::Readable, QDir::Time)) {
            if (PhotoDecoder::isKnownImageExtension(sib.suffix())) {
                QVariantMap m;
                m.insert(QStringLiteral("filePath"), sib.absoluteFilePath());
                m.insert(QStringLiteral("fileName"), sib.fileName());
                m.insert(QStringLiteral("folderPath"), sib.absolutePath());
                folderItems.append(m);
            }
        }
        if (!folderItems.isEmpty()) {
            displayedPhotos_ = folderItems;
            emit viewChanged();
            for (int i = 0; i < displayedPhotos_.size(); ++i) {
                if (displayedPhotos_.at(i).toMap().value(QStringLiteral("filePath")).toString() == abs) {
                    loadCurrentImageAt(i);
                    return true;
                }
            }
        }
    }

    loadStandaloneImage(abs);
    return true;
}

bool PhotosController::openFiles(const QStringList& paths) {
    if (paths.isEmpty()) {
        return false;
    }
    QVariantList items;
    for (const QString& p : paths) {
        const QFileInfo fi(p.trimmed());
        if (fi.exists() && fi.isFile()) {
            QVariantMap m;
            m.insert(QStringLiteral("filePath"), fi.absoluteFilePath());
            m.insert(QStringLiteral("fileName"), fi.fileName());
            m.insert(QStringLiteral("folderPath"), fi.absolutePath());
            items.append(m);
        }
    }
    if (items.isEmpty()) {
        setError(QStringLiteral("No valid image files selected."));
        return false;
    }
    displayedPhotos_ = items;
    emit viewChanged();
    loadCurrentImageAt(0);
    return true;
}

void PhotosController::openDroppedUrls(const QList<QUrl>& urls) {
    QStringList paths;
    for (const QUrl& u : urls) {
        if (u.isLocalFile()) {
            paths.append(u.toLocalFile());
        }
    }
    if (!paths.isEmpty()) {
        openFiles(paths);
    }
}

void PhotosController::openAlbum(const QString& folderPath) {
    section_ = QStringLiteral("albums");
    selectedAlbumPath_ = folderPath;
    viewerOpen_ = false;
    rebuildDisplayedPhotos();
    emit viewerChanged();
}

void PhotosController::backToAlbums() {
    selectedAlbumPath_.clear();
    viewerOpen_ = false;
    rebuildDisplayedPhotos();
    emit viewerChanged();
}

void PhotosController::closeViewer() {
    viewerOpen_ = false;
    fullscreen_ = false;
    slideshowActive_ = false;
    slideshowTimer_.stop();
    emit viewerChanged();
    emit transformChanged();
}

void PhotosController::selectPhoto(int index) {
    loadCurrentImageAt(index);
}

void PhotosController::loadCurrentImageAt(int index) {
    if (index < 0 || index >= displayedPhotos_.size()) {
        return;
    }
    currentIndex_ = index;
    const QString path = displayedPhotos_.at(index).toMap().value(QStringLiteral("filePath")).toString();
    loadStandaloneImage(path);
}

void PhotosController::loadStandaloneImage(const QString& filePath) {
    clearFeedback();
    currentPath_ = filePath;
    const PhotoMetadata meta = PhotoDecoder::probeMetadata(filePath);
    currentMetadata_ = PhotoDecoder::metadataToVariant(meta);
    currentAnimated_ = meta.animated;
    imageError_ = meta.decodable ? QString() : meta.errorText;

    viewerOpen_ = true;
    zoomLevel_ = 1.0;
    rotation_ = 0;
    fitToWindow_ = true;
    emit viewerChanged();
    emit transformChanged();
}

void PhotosController::nextImage() {
    if (displayedPhotos_.isEmpty()) {
        return;
    }
    const int next = (currentIndex_ + 1) % displayedPhotos_.size();
    loadCurrentImageAt(next);
}

void PhotosController::previousImage() {
    if (displayedPhotos_.isEmpty()) {
        return;
    }
    const int prev = (currentIndex_ - 1 + displayedPhotos_.size()) % displayedPhotos_.size();
    loadCurrentImageAt(prev);
}

void PhotosController::zoomIn() {
    setZoomLevel(zoomLevel_ * 1.25);
}

void PhotosController::zoomOut() {
    setZoomLevel(zoomLevel_ / 1.25);
}

void PhotosController::fitToScreen() {
    zoomLevel_ = 1.0;
    fitToWindow_ = true;
    emit transformChanged();
}

void PhotosController::actualSize() {
    zoomLevel_ = 1.0;
    fitToWindow_ = false;
    emit transformChanged();
}

void PhotosController::rotateLeft() {
    rotation_ = (rotation_ - 90 + 360) % 360;
    emit transformChanged();
}

void PhotosController::rotateRight() {
    rotation_ = (rotation_ + 90) % 360;
    emit transformChanged();
}

void PhotosController::toggleFullscreen() {
    setFullscreen(!fullscreen_);
}

void PhotosController::toggleSlideshow() {
    if (displayedPhotos_.size() <= 1) {
        slideshowActive_ = false;
        slideshowTimer_.stop();
        setStatus(QStringLiteral("Slideshow requires at least 2 photos."));
        emit transformChanged();
        return;
    }
    slideshowActive_ = !slideshowActive_;
    if (slideshowActive_) {
        if (!viewerOpen_) {
            loadCurrentImageAt(0);
        }
        slideshowTimer_.start();
    } else {
        slideshowTimer_.stop();
    }
    emit transformChanged();
}

void PhotosController::toggleFavourite() {
    if (indexService_ && !currentPath_.isEmpty()) {
        indexService_->toggleFavourite(currentPath_);
        emit viewerChanged();
    }
}

void PhotosController::toggleFavouriteAt(const QString& filePath) {
    if (indexService_ && !filePath.isEmpty()) {
        indexService_->toggleFavourite(filePath);
        if (filePath == currentPath_) {
            emit viewerChanged();
        }
    }
}

QString PhotosController::uniqueCopyPath(const QString& srcPath) {
    const QFileInfo fi(srcPath);
    const QString dir = fi.absolutePath();
    const QString base = fi.completeBaseName();
    const QString ext = fi.suffix();
    for (int i = 1; i < 10000; ++i) {
        const QString candidate = ext.isEmpty()
            ? QDir(dir).filePath(QStringLiteral("%1 (Copy %2)").arg(base).arg(i))
            : QDir(dir).filePath(QStringLiteral("%1 (Copy %2).%3").arg(base).arg(i).arg(ext));
        if (!QFileInfo::exists(candidate)) {
            return candidate;
        }
    }
    return {};
}

bool PhotosController::copyCurrentImage() {
    clearFeedback();
    if (currentPath_.isEmpty() || !QFileInfo::exists(currentPath_)) {
        setError(QStringLiteral("No image selected to copy."));
        return false;
    }
    const QString dst = uniqueCopyPath(currentPath_);
    if (dst.isEmpty() || !QFile::copy(currentPath_, dst)) {
        setError(QStringLiteral("Permission denied copying image."));
        return false;
    }
    setStatus(QStringLiteral("Copied to %1").arg(QFileInfo(dst).fileName()));
    if (indexService_) {
        indexService_->scanAsync();
    }
    return true;
}

bool PhotosController::renameCurrentImage(const QString& newName) {
    clearFeedback();
    const QString clean = QFileInfo(newName.trimmed()).fileName();
    if (currentPath_.isEmpty() || clean.isEmpty() || clean == QStringLiteral(".") || clean == QStringLiteral("..")) {
        setError(QStringLiteral("Invalid file name."));
        return false;
    }
    const QFileInfo fi(currentPath_);
    const QString target = QDir(fi.absolutePath()).filePath(clean);
    if (target == currentPath_) {
        return true;
    }
    if (QFileInfo::exists(target)) {
        setError(QStringLiteral("A file named '%1' already exists.").arg(clean));
        return false;
    }
    if (!QFile::rename(currentPath_, target)) {
        setError(QStringLiteral("Permission denied renaming image."));
        return false;
    }
    if (thumbProvider_) {
        thumbProvider_->evictPath(currentPath_);
    }
    if (indexService_ && indexService_->isFavourite(currentPath_)) {
        indexService_->setFavourite(currentPath_, false);
        indexService_->setFavourite(target, true);
    }
    currentPath_ = target;
    loadStandaloneImage(target);
    setStatus(QStringLiteral("Renamed to %1").arg(clean));
    if (indexService_) {
        indexService_->scanAsync();
    }
    return true;
}

bool PhotosController::deleteCurrentImage() {
    clearFeedback();
    if (currentPath_.isEmpty() || !QFileInfo::exists(currentPath_)) {
        setError(QStringLiteral("Image file no longer exists."));
        return false;
    }
    const QString oldPath = currentPath_;
    if (!QFile::remove(oldPath)) {
        setError(QStringLiteral("Permission denied deleting image."));
        return false;
    }
    if (thumbProvider_) {
        thumbProvider_->evictPath(oldPath);
    }
    if (indexService_ && indexService_->isFavourite(oldPath)) {
        indexService_->setFavourite(oldPath, false);
    }
    if (currentIndex_ >= 0 && currentIndex_ < displayedPhotos_.size()) {
        displayedPhotos_.removeAt(currentIndex_);
    }
    setStatus(QStringLiteral("Deleted %1").arg(QFileInfo(oldPath).fileName()));
    if (displayedPhotos_.isEmpty()) {
        currentPath_.clear();
        currentIndex_ = -1;
        closeViewer();
    } else {
        const int nextIdx = std::min(currentIndex_, static_cast<int>(displayedPhotos_.size()) - 1);
        loadCurrentImageAt(nextIdx);
    }
    if (indexService_) {
        indexService_->scanAsync();
    }
    return true;
}

void PhotosController::setCurrentAsWallpaper() {
    clearFeedback();
    if (currentPath_.isEmpty() || !imageError_.isEmpty()) {
        setError(QStringLiteral("Cannot set unreadable image as wallpaper."));
        return;
    }
    emit wallpaperRequested(currentPath_);
    setStatus(QStringLiteral("Desktop wallpaper updated."));
}

void PhotosController::browseContainingFolder() {
    if (!currentPath_.isEmpty()) {
        emit openFolderRequested(QFileInfo(currentPath_).absolutePath());
    }
}

bool PhotosController::addCustomFolder(const QString& folderPath) {
    clearFeedback();
    if (!indexService_ || !indexService_->addCustomFolder(folderPath)) {
        setError(QStringLiteral("Folder does not exist or is not readable."));
        return false;
    }
    setStatus(QStringLiteral("Added folder to Photos."));
    return true;
}

void PhotosController::setStatus(const QString& msg) {
    statusMessage_ = msg;
    errorMessage_.clear();
    emit feedbackChanged();
}

void PhotosController::setError(const QString& msg) {
    errorMessage_ = msg;
    statusMessage_.clear();
    emit feedbackChanged();
}

void PhotosController::clearFeedback() {
    if (!statusMessage_.isEmpty() || !errorMessage_.isEmpty()) {
        statusMessage_.clear();
        errorMessage_.clear();
        emit feedbackChanged();
    }
}

} // namespace os::photos
