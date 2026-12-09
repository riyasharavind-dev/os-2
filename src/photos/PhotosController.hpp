#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

namespace os::photos {

class PhotoIndexService;
class PhotoThumbnailProvider;

/**
 * @brief Application controller for the native OS Photos gallery and image viewer.
 */
class PhotosController : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString section READ section WRITE setSection NOTIFY viewChanged)
    Q_PROPERTY(QString selectedAlbumPath READ selectedAlbumPath NOTIFY viewChanged)
    Q_PROPERTY(QString selectedAlbumName READ selectedAlbumName NOTIFY viewChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY viewChanged)
    Q_PROPERTY(QVariantList displayedPhotos READ displayedPhotos NOTIFY viewChanged)

    Q_PROPERTY(bool viewerOpen READ viewerOpen NOTIFY viewerChanged)
    Q_PROPERTY(int currentIndex READ currentIndex NOTIFY viewerChanged)
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY viewerChanged)
    Q_PROPERTY(QString currentFileName READ currentFileName NOTIFY viewerChanged)
    Q_PROPERTY(QString currentUrl READ currentUrl NOTIFY viewerChanged)
    Q_PROPERTY(bool currentAnimated READ currentAnimated NOTIFY viewerChanged)
    Q_PROPERTY(bool currentFavourite READ currentFavourite NOTIFY viewerChanged)
    Q_PROPERTY(QVariantMap currentMetadata READ currentMetadata NOTIFY viewerChanged)
    Q_PROPERTY(QString imageError READ imageError NOTIFY viewerChanged)

    Q_PROPERTY(double zoomLevel READ zoomLevel WRITE setZoomLevel NOTIFY transformChanged)
    Q_PROPERTY(int rotation READ rotation NOTIFY transformChanged)
    Q_PROPERTY(bool fitToWindow READ fitToWindow NOTIFY transformChanged)
    Q_PROPERTY(bool fullscreen READ fullscreen WRITE setFullscreen NOTIFY transformChanged)
    Q_PROPERTY(bool slideshowActive READ slideshowActive NOTIFY transformChanged)

    Q_PROPERTY(QVariantList formatReport READ formatReport CONSTANT)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY feedbackChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY feedbackChanged)

public:
    explicit PhotosController(PhotoIndexService* indexService,
                              PhotoThumbnailProvider* thumbProvider = nullptr,
                              QObject* parent = nullptr);

    QString section() const { return section_; }
    void setSection(const QString& section);
    QString selectedAlbumPath() const { return selectedAlbumPath_; }
    QString selectedAlbumName() const;
    QString searchQuery() const { return searchQuery_; }
    void setSearchQuery(const QString& query);
    QVariantList displayedPhotos() const { return displayedPhotos_; }

    bool viewerOpen() const { return viewerOpen_; }
    int currentIndex() const { return currentIndex_; }
    QString currentPath() const { return currentPath_; }
    QString currentFileName() const;
    QString currentUrl() const;
    bool currentAnimated() const { return currentAnimated_; }
    bool currentFavourite() const;
    QVariantMap currentMetadata() const { return currentMetadata_; }
    QString imageError() const { return imageError_; }

    double zoomLevel() const { return zoomLevel_; }
    void setZoomLevel(double zoom);
    int rotation() const { return rotation_; }
    bool fitToWindow() const { return fitToWindow_; }
    bool fullscreen() const { return fullscreen_; }
    void setFullscreen(bool fs);
    bool slideshowActive() const { return slideshowActive_; }

    QVariantList formatReport() const;
    QString statusMessage() const { return statusMessage_; }
    QString errorMessage() const { return errorMessage_; }

    Q_INVOKABLE void openGalleryHome();
    Q_INVOKABLE bool openFile(const QString& path);
    Q_INVOKABLE bool openFiles(const QStringList& paths);
    Q_INVOKABLE void openDroppedUrls(const QList<QUrl>& urls);
    Q_INVOKABLE void openAlbum(const QString& folderPath);
    Q_INVOKABLE void backToAlbums();
    Q_INVOKABLE void closeViewer();
    Q_INVOKABLE void selectPhoto(int index);
    Q_INVOKABLE void nextImage();
    Q_INVOKABLE void previousImage();

    Q_INVOKABLE void zoomIn();
    Q_INVOKABLE void zoomOut();
    Q_INVOKABLE void fitToScreen();
    Q_INVOKABLE void actualSize();
    Q_INVOKABLE void rotateLeft();
    Q_INVOKABLE void rotateRight();
    Q_INVOKABLE void toggleFullscreen();
    Q_INVOKABLE void toggleSlideshow();

    Q_INVOKABLE void toggleFavourite();
    Q_INVOKABLE void toggleFavouriteAt(const QString& filePath);
    Q_INVOKABLE bool copyCurrentImage();
    Q_INVOKABLE bool renameCurrentImage(const QString& newName);
    Q_INVOKABLE bool deleteCurrentImage();
    Q_INVOKABLE void setCurrentAsWallpaper();
    Q_INVOKABLE void browseContainingFolder();
    Q_INVOKABLE bool addCustomFolder(const QString& folderPath);
    Q_INVOKABLE void clearFeedback();

signals:
    void viewChanged();
    void viewerChanged();
    void transformChanged();
    void feedbackChanged();
    void wallpaperRequested(const QString& filePath);
    void openFolderRequested(const QString& folderPath);

private:
    void rebuildDisplayedPhotos();
    void loadCurrentImageAt(int index);
    void loadStandaloneImage(const QString& filePath);
    void setStatus(const QString& msg);
    void setError(const QString& msg);
    static QString uniqueCopyPath(const QString& srcPath);

    PhotoIndexService* indexService_ = nullptr;
    PhotoThumbnailProvider* thumbProvider_ = nullptr;

    QString section_ = QStringLiteral("photos");
    QString selectedAlbumPath_;
    QString searchQuery_;
    QVariantList displayedPhotos_;

    bool viewerOpen_ = false;
    int currentIndex_ = -1;
    QString currentPath_;
    bool currentAnimated_ = false;
    QVariantMap currentMetadata_;
    QString imageError_;

    double zoomLevel_ = 1.0;
    int rotation_ = 0;
    bool fitToWindow_ = true;
    bool fullscreen_ = false;
    bool slideshowActive_ = false;
    QTimer slideshowTimer_;

    QString statusMessage_;
    QString errorMessage_;
};

} // namespace os::photos
