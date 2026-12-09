#include "PhotoDecoder.hpp"
#include "PhotoIndexService.hpp"
#include "PhotosController.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::photos::PhotoDecoder;
using os::photos::PhotoIndexService;
using os::photos::PhotoMetadata;
using os::photos::PhotosController;

namespace {

void createTestImage(const QString& path, int w, int h, const QColor& color) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QImage img(w, h, QImage::Format_RGBA8888);
    img.fill(color);
    CHECK(img.save(path));
}

void createCorruptFile(const QString& path) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile f(path);
    CHECK(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
    f.write("not-a-valid-image-payload");
}

} // namespace

int main(int argc, char** argv) {
    QGuiApplication app(argc, argv);

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    const QString homeDir = tempDir.path() + QStringLiteral("/home");
    const QString picDir = homeDir + QStringLiteral("/Pictures");
    const QString shotDir = picDir + QStringLiteral("/Screenshots");
    const QString dlDir = homeDir + QStringLiteral("/Downloads");
    const QString hiddenDir = picDir + QStringLiteral("/.hidden_cache");
    const QString cfgPath = tempDir.path() + QStringLiteral("/photos.conf");
    const QString cacheDir = tempDir.path() + QStringLiteral("/cache");

    const QString img1 = picDir + QStringLiteral("/sunset.png");
    const QString img2 = shotDir + QStringLiteral("/screen.png");
    const QString img3 = dlDir + QStringLiteral("/banner.bmp");
    const QString hiddenImg = hiddenDir + QStringLiteral("/ignored.png");
    const QString corruptImg = picDir + QStringLiteral("/broken.png");

    createTestImage(img1, 800, 600, QColor(220, 80, 40));
    createTestImage(img2, 1280, 720, QColor(40, 120, 220));
    createTestImage(img3, 640, 480, QColor(40, 180, 90));
    createTestImage(hiddenImg, 100, 100, QColor(10, 10, 10));
    createCorruptFile(corruptImg);

    // 1. Decoder capability & safe corrupt-file handling
    CHECK(PhotoDecoder::isKnownImageFile(img1));
    CHECK(PhotoDecoder::isKnownImageExtension(QStringLiteral("cr2")));
    CHECK(!PhotoDecoder::runtimeSupportedFormats().isEmpty());
    CHECK(!PhotoDecoder::formatAvailabilityReport().isEmpty());

    const PhotoMetadata m1 = PhotoDecoder::probeMetadata(img1);
    CHECK(m1.decodable);
    CHECK(m1.width == 800 && m1.height == 600);

    QString thumbErr;
    const QImage thumb = PhotoDecoder::decodeThumbnail(img2, 200, &thumbErr);
    CHECK(!thumb.isNull());
    CHECK(thumb.width() <= 200 && thumb.height() <= 200);

    const PhotoMetadata badMeta = PhotoDecoder::probeMetadata(corruptImg);
    CHECK(!badMeta.decodable);
    CHECK(!badMeta.errorText.isEmpty());
    QString badErr;
    CHECK(PhotoDecoder::decodeFullImage(corruptImg, 2048, &badErr).isNull());
    CHECK(!badErr.isEmpty());

    // 2. Background/incremental discovery, exclusions, albums, and chronological grouping
    PhotoIndexService index;
    index.setHomeRootForTesting(homeDir);
    index.setSettingsPathForTesting(cfgPath);
    index.setCacheDirForTesting(cacheDir);
    index.scanNow();

    CHECK(index.totalCount() == 4); // img1, img2, img3, corruptImg (hiddenImg excluded)
    CHECK(index.albums().size() == 3); // Pictures, Screenshots, Downloads
    CHECK(index.photos().first().toMap().value(QStringLiteral("dateGroup")).toString() == QStringLiteral("Today"));

    // Search filtering
    CHECK(index.filterPhotos(QStringLiteral("photos"), QString(), QStringLiteral("sunset")).size() == 1);
    CHECK(index.filterPhotos(QStringLiteral("photos"), QString(), QStringLiteral("bmp")).size() == 1);

    // 3. Favourites persistence across fresh index instance
    index.setFavourite(img1, true);
    CHECK(index.favouritePhotos().size() == 1);
    {
        PhotoIndexService reloaded;
        reloaded.setHomeRootForTesting(homeDir);
        reloaded.setSettingsPathForTesting(cfgPath);
        reloaded.setCacheDirForTesting(cacheDir);
        reloaded.scanNow();
        CHECK(reloaded.isFavourite(img1));
        CHECK(reloaded.favouritePhotos().size() == 1);
    }

    // 4. PhotosController viewer navigation, zoom/rotate, file ops, wallpaper signal
    PhotosController controller(&index);
    controller.openGalleryHome();
    CHECK(!controller.viewerOpen());

    CHECK(controller.openFile(img1));
    CHECK(controller.viewerOpen());
    CHECK(controller.currentPath() == img1);

    controller.zoomIn();
    CHECK(controller.zoomLevel() > 1.0);
    controller.fitToScreen();
    CHECK(controller.fitToWindow());
    controller.actualSize();
    CHECK(!controller.fitToWindow());

    controller.rotateRight();
    CHECK(controller.rotation() == 90);
    controller.rotateLeft();
    CHECK(controller.rotation() == 0);

    QString wallpaperTarget;
    QObject::connect(&controller, &PhotosController::wallpaperRequested,
                     [&wallpaperTarget](const QString& p) { wallpaperTarget = p; });
    controller.setCurrentAsWallpaper();
    CHECK(wallpaperTarget == img1);

    CHECK(controller.copyCurrentImage());
    CHECK(controller.renameCurrentImage(QStringLiteral("sunset_renamed.png")));
    CHECK(QFileInfo::exists(picDir + QStringLiteral("/sunset_renamed.png")));
    CHECK(controller.deleteCurrentImage());
    CHECK(!QFileInfo::exists(picDir + QStringLiteral("/sunset_renamed.png")));

    // 5. Empty, missing, non-image, and permission-denied Pictures directory scenarios
    {
        QTemporaryDir emptyHome;
        CHECK(emptyHome.isValid());
        PhotoIndexService emptyIdx;
        emptyIdx.setHomeRootForTesting(emptyHome.path());
        emptyIdx.setSettingsPathForTesting(emptyHome.path() + QStringLiteral("/photos.conf"));
        emptyIdx.setCacheDirForTesting(emptyHome.path() + QStringLiteral("/cache"));

        // Missing Pictures folder
        emptyIdx.scanNow();
        CHECK(emptyIdx.totalCount() == 0);

        // Empty Pictures folder + non-image file
        const QString emptyPic = emptyHome.path() + QStringLiteral("/Pictures");
        CHECK(QDir().mkpath(emptyPic));
        createCorruptFile(emptyPic + QStringLiteral("/readme.txt"));
        emptyIdx.scanNow();
        CHECK(emptyIdx.totalCount() == 0);

        // Permission-denied subfolder skipped gracefully
        const QString lockedDir = emptyPic + QStringLiteral("/locked");
        CHECK(QDir().mkpath(lockedDir));
        QFile::setPermissions(lockedDir, QFileDevice::Permissions());
        emptyIdx.scanNow();
        CHECK(emptyIdx.totalCount() == 0);
        QFile::setPermissions(lockedDir, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);

        // Repeated Gallery Home launches & QML component load check (empty state)
        auto* thumbProvider = new os::photos::PhotoThumbnailProvider(emptyHome.path() + QStringLiteral("/thumbs"));
        PhotosController emptyCtrl(&emptyIdx, thumbProvider);
        for (int i = 0; i < 3; ++i) {
            emptyCtrl.openGalleryHome();
            CHECK(!emptyCtrl.viewerOpen());
        }

        QQmlEngine engine;
        engine.addImageProvider(QStringLiteral("photothumb"), thumbProvider);
        engine.rootContext()->setContextProperty(QStringLiteral("photoIndexService"), &emptyIdx);
        engine.rootContext()->setContextProperty(QStringLiteral("photosController"), &emptyCtrl);

        QQmlComponent winComp(&engine, QUrl(QStringLiteral("qrc:/qml/apps/PhotosWindow.qml")));
        if (winComp.status() != QQmlComponent::Ready) {
            std::cerr << "PhotosWindow.qml load error: " << winComp.errorString().toStdString() << "\n";
            std::exit(1);
        }
        QObject* winObj = winComp.create();
        CHECK(winObj != nullptr);
        delete winObj;
    }

    std::cout << "test_photos: all assertions passed\n";
    return 0;
}
