#include "PhotoDecoder.hpp"
#include "PhotoIndexService.hpp"
#include "PhotosController.hpp"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QStringList>
#include <QUrl>

int main(int argc, char** argv) {
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("Photos"));
    app.setOrganizationName(QStringLiteral("ProjectOS"));

    os::photos::PhotoIndexService photoIndex;
    auto* thumbProvider = new os::photos::PhotoThumbnailProvider();
    os::photos::PhotosController photosController(&photoIndex, thumbProvider);

    const QStringList args = app.arguments().mid(1);
    if (args.size() == 1) {
        photosController.openFile(args.first());
    } else if (args.size() > 1) {
        photosController.openFiles(args);
    } else {
        photosController.openGalleryHome();
    }

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("photothumb"), thumbProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("photoIndexService"), &photoIndex);
    engine.rootContext()->setContextProperty(QStringLiteral("photosController"), &photosController);
    engine.load(QUrl(QStringLiteral("qrc:/qml/PhotosStandalone.qml")));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }
    return app.exec();
}
