#include "os/common/Logger.hpp"
#include "os/display/DisplayManager.hpp"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QScreen>
#include <iostream>

int main(int argc, char* argv[]) {
    os::common::Logger::info("os-display-probe", "Starting DRM/KMS and Qt EGLFS display probe");

    os::display::DisplayManager displayManager;
    auto drm = displayManager.probeDrm();

    std::cout << "=== DRM/KMS Probe ===\n";
    std::cout << "Device exists:      " << (drm.deviceExists ? "yes" : "no") << "\n";
    std::cout << "Device accessible:  " << (drm.deviceAccessible ? "yes" : "no") << "\n";
    std::cout << "DRM resources ok:   " << (drm.drmResourcesOk ? "yes" : "no") << "\n";
    std::cout << "Connected output:   " << (drm.connectedOutput ? "yes" : "no") << "\n";
    if (!drm.driverName.empty()) {
        std::cout << "DRM driver:         " << drm.driverName << "\n";
    }
    if (drm.connectedOutput) {
        std::cout << "Connector:          " << drm.connectorName << "\n";
        std::cout << "Preferred mode:     " << drm.width << "x" << drm.height
                  << " @ " << drm.refreshHz << "Hz\n";
    }
    if (!drm.errorMessage.empty()) {
        std::cout << "DRM note/error:     " << drm.errorMessage << "\n";
    }

    std::string ttyError;
    bool ttyOk = displayManager.checkTtyAccess(&ttyError);
    std::cout << "TTY access:         " << (ttyOk ? "ok" : ttyError) << "\n";
    std::cout << "=====================\n" << std::flush;

    displayManager.configureQtEnvironment();

    QGuiApplication app(argc, argv);

    QString platformName = QGuiApplication::platformName();
    QScreen* primary = QGuiApplication::primaryScreen();
    QSize screenSize = primary ? primary->size() : QSize(0, 0);

    os::common::Logger::info("os-display-probe",
                             "Qt initialized: platform=" + platformName.toStdString() +
                             ", resolution=" + std::to_string(screenSize.width()) + "x" +
                             std::to_string(screenSize.height()));

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("probePlatform", platformName);
    engine.rootContext()->setContextProperty("probeDrmDriver", QString::fromStdString(drm.driverName));
    engine.rootContext()->setContextProperty("probeConnector", QString::fromStdString(drm.connectorName));
    engine.rootContext()->setContextProperty(
        "probeResolution",
        QString("%1x%2").arg(screenSize.width()).arg(screenSize.height()));

    const QUrl url(QStringLiteral("qrc:/qml/ProbeScreen.qml"));
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreated,
        &app,
        [url](QObject* obj, const QUrl& objUrl) {
            if (!obj && url == objUrl) {
                os::common::Logger::error("os-display-probe", "Failed to load ProbeScreen.qml");
                QCoreApplication::exit(1);
            }
        },
        Qt::QueuedConnection);

    engine.load(url);
    return app.exec();
}
