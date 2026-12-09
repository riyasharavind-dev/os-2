#include "BatteryMonitor.hpp"
#include "ControlCenterController.hpp"
#include "FileIndexService.hpp"
#include "NotificationManager.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTextStream>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::shell::BatteryMonitor;
using os::shell::ControlCenterController;
using os::shell::FileIndexService;
using os::shell::NotificationManager;

namespace {

void writeFile(const QString& path, const QString& content) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile f(path);
    CHECK(f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate));
    QTextStream out(&f);
    out << content;
}

QString readFile(const QString& path) {
    QFile f(path);
    CHECK(f.open(QIODevice::ReadOnly | QIODevice::Text));
    return QString::fromUtf8(f.readAll()).trimmed();
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    const QString cfgPath = tempDir.path() + QStringLiteral("/control-center.conf");
    const QString sysRoot = tempDir.path() + QStringLiteral("/sys");

    BatteryMonitor battery;
    battery.setSysfsRootForTesting(tempDir.path() + QStringLiteral("/power_supply"));
    NotificationManager notifications;
    FileIndexService fileIndex;
    fileIndex.setHomeRootForTesting(tempDir.path() + QStringLiteral("/home"));

    // 1. Unsupported hardware handling when sysfs & external tools are absent
    {
        ControlCenterController cc(nullptr, &battery, &notifications, &fileIndex);
        cc.setProbeExternalToolsForTesting(false);
        cc.setSettingsPathForTesting(cfgPath);
        cc.setSysfsRootForTesting(sysRoot);

        CHECK(!cc.wifiAvailable());
        CHECK(!cc.bluetoothAvailable());
        CHECK(!cc.brightnessAvailable());
        CHECK(!cc.audioAvailable());
        CHECK(!cc.nightLightAvailable());
        CHECK(!cc.autoRotateAvailable());
        CHECK(!cc.recordingAvailable());

        cc.setWifiEnabled(true);
        CHECK(!cc.wifiEnabled());
        CHECK(!cc.lastFeedback().isEmpty());

        cc.setBrightness(80);
        CHECK(!cc.lastFeedback().isEmpty());

        cc.setVolume(60);
        CHECK(!cc.lastFeedback().isEmpty());

        cc.toggleScreenRecording();
        CHECK(!cc.recording());
        CHECK(!cc.lastFeedback().isEmpty());
    }

    // 2. Real sysfs backlight, ethernet, and accelerometer detection
    writeFile(sysRoot + QStringLiteral("/class/backlight/intel_backlight/max_brightness"), QStringLiteral("1000\n"));
    writeFile(sysRoot + QStringLiteral("/class/backlight/intel_backlight/brightness"), QStringLiteral("500\n"));
    writeFile(sysRoot + QStringLiteral("/class/net/eth0/operstate"), QStringLiteral("up\n"));
    writeFile(sysRoot + QStringLiteral("/bus/iio/devices/iio:device0/in_accel_x_raw"), QStringLiteral("12\n"));

    {
        ControlCenterController cc(nullptr, &battery, &notifications, &fileIndex);
        cc.setProbeExternalToolsForTesting(false);
        cc.setSettingsPathForTesting(cfgPath);
        cc.setSysfsRootForTesting(sysRoot);

        CHECK(cc.brightnessAvailable());
        CHECK(cc.brightness() == 50);
        cc.setBrightness(75);
        CHECK(cc.brightness() == 75);
        CHECK(readFile(sysRoot + QStringLiteral("/class/backlight/intel_backlight/brightness")) == QStringLiteral("750"));

        CHECK(cc.ethernetConnected());
        CHECK(cc.ethernetInterface() == QStringLiteral("eth0"));
        CHECK(cc.autoRotateAvailable());

        // 3. Do Not Disturb & Focus Mode integration with NotificationManager
        cc.setDoNotDisturb(true);
        CHECK(cc.doNotDisturb());
        CHECK(notifications.doNotDisturb());
        notifications.notify(QStringLiteral("Test"), QStringLiteral("Suppressed popup"));
        CHECK(!notifications.hasNotification());
        CHECK(notifications.notifications().size() == 1);
        cc.setDoNotDisturb(false);
        CHECK(!notifications.doNotDisturb());

        // 4. Quick Actions customization & persistence
        CHECK(cc.activeActionIds().size() == 8);
        cc.removeQuickAction(QStringLiteral("airplane"));
        CHECK(!cc.activeActionIds().contains(QStringLiteral("airplane")));
        cc.addQuickAction(QStringLiteral("lock"));
        CHECK(cc.activeActionIds().contains(QStringLiteral("lock")));
        const QString firstBefore = cc.activeActionIds().first();
        cc.moveQuickAction(0, 1);
        CHECK(cc.activeActionIds().at(1) == firstBefore);

        // Dark Mode persistence
        cc.setDarkMode(true);
        CHECK(cc.darkMode());

        // Shortcut signals
        QString requestedSection;
        QObject::connect(&cc, &ControlCenterController::openSettingsRequested,
                         [&requestedSection](const QString& sec) { requestedSection = sec; });
        cc.requestOpenSettings(QStringLiteral("display"));
        CHECK(requestedSection == QStringLiteral("display"));
    }

    // 5. Verify persistence across fresh ControlCenterController instance
    {
        ControlCenterController ccReloaded(nullptr, &battery, &notifications, &fileIndex);
        ccReloaded.setProbeExternalToolsForTesting(false);
        ccReloaded.setSettingsPathForTesting(cfgPath);

        CHECK(ccReloaded.darkMode());
        CHECK(!ccReloaded.activeActionIds().contains(QStringLiteral("airplane")));
        CHECK(ccReloaded.activeActionIds().contains(QStringLiteral("lock")));

        ccReloaded.resetQuickActions();
        CHECK(ccReloaded.activeActionIds().size() == 8);
        CHECK(ccReloaded.activeActionIds().contains(QStringLiteral("airplane")));
    }

    std::cout << "test_control_center: all assertions passed\n";
    return 0;
}
