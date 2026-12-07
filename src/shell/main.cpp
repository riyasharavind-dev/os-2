#include "ShellController.hpp"
#include "os/common/Config.hpp"
#include "os/common/Logger.hpp"
#include "os/display/DisplayManager.hpp"
#include "os/wallpaper/WallpaperManager.hpp"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <cstdlib>
#include <unistd.h>

namespace {

std::string resolveConfigPath(const char* envVar, const char* defaultPath) {
    if (const char* overridePath = std::getenv(envVar)) {
        if (*overridePath != '\0') {
            return overridePath;
        }
    }
    return defaultPath;
}

QString resolveAssetUrl(const std::string& filePath, const QString& fallbackQrc) {
    if (!filePath.empty() && access(filePath.c_str(), R_OK) == 0) {
        return QStringLiteral("file://") + QString::fromStdString(filePath);
    }
    return fallbackQrc;
}

} // namespace

int main(int argc, char* argv[]) {
    os::common::Logger::info("os-shell", "Starting OS Shell v0.1");

    os::common::Config osConf;
    osConf.loadFromFile(resolveConfigPath("OS_CONF_PATH", OS_DEFAULT_CONF_PATH));

    os::display::DisplayConfig dispConf;
    dispConf.qtPlatform = osConf.getString("qt_platform", "eglfs");
    dispConf.eglfsIntegration = osConf.getString("eglfs_integration", "eglfs_kms");
    dispConf.drmDevice = osConf.getString("drm_device", "/dev/dri/card0");
    dispConf.ttyDevice = osConf.getString("tty_device", "/dev/tty1");

    os::display::DisplayManager displayManager(dispConf);
    displayManager.configureQtEnvironment();

    QGuiApplication app(argc, argv);

    os::shell::ShellConfig shellConfig;
    shellConfig.osName = QString::fromStdString(osConf.getString("os_name", "Project OS"));
    shellConfig.logoUrl = resolveAssetUrl(
        osConf.getString("logo_path", ""),
        QStringLiteral("qrc:/assets/logo.png"));
    shellConfig.bootMinDurationMs = osConf.getInt("boot_min_duration_ms", 1500);
    shellConfig.pamService = QString::fromStdString(osConf.getString("pam_service", "os-login"));

    os::wallpaper::WallpaperManager wallpaperManager;
    wallpaperManager.loadFromConfigFile(
        resolveConfigPath("OS_DESKTOP_CONF_PATH", OS_DEFAULT_DESKTOP_CONF_PATH));

    os::shell::ShellController controller(shellConfig, std::move(wallpaperManager));

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("shellController", &controller);

    const QUrl url(QStringLiteral("qrc:/qml/Main.qml"));
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreated,
        &app,
        [url](QObject* obj, const QUrl& objUrl) {
            if (!obj && url == objUrl) {
                os::common::Logger::error("os-shell", "Failed to load qrc:/qml/Main.qml");
                QCoreApplication::exit(1);
            }
        },
        Qt::QueuedConnection);

    engine.load(url);
    return app.exec();
}
