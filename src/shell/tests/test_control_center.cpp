#include "BatteryMonitor.hpp"
#include "ControlCenterController.hpp"
#include "FileIndexService.hpp"
#include "NotificationManager.hpp"
#include "WifiService.hpp"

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

        notifications.clearAll();
        QString actionType;
        QString actionTarget;
        QObject::connect(&notifications, &NotificationManager::navigateRequested,
                         [&actionType, &actionTarget](const QString& type, const QString& target) {
            actionType = type;
            actionTarget = target;
        });
        notifications.notifyWithAction(
            QStringLiteral("System Update Available"),
            QStringLiteral("Commit abcdef1 is available."),
            QStringLiteral("SYSTEM UPDATE"),
            QStringLiteral("settings"),
            QStringLiteral("update"));
        CHECK(notifications.hasNotification());
        notifications.openNotification(notifications.activeId());
        CHECK(actionType == QStringLiteral("settings"));
        CHECK(actionTarget == QStringLiteral("update"));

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

    // 6. Verify WifiService parsing, SSID validation, and shared ControlCenter synchronization
    {
        CHECK(os::shell::WifiService::isValidSsid(QStringLiteral("Nanba")));
        CHECK(!os::shell::WifiService::isValidSsid(QString()));
        CHECK(!os::shell::WifiService::isValidSsid(QStringLiteral("Bad\nSSID")));
        const QStringList connectArgs = os::shell::WifiService::wifiConnectArguments(
            QStringLiteral("Nanba"), QStringLiteral("os-wifi-test"), true);
        CHECK(connectArgs.contains(QStringLiteral("save")));
        CHECK(connectArgs.contains(QStringLiteral("no")));
        CHECK(connectArgs.contains(QStringLiteral("Nanba")));
        CHECK(!connectArgs.contains(QStringLiteral("sample-secret")));
        const QStringList activateArgs = os::shell::WifiService::wifiActivateArguments(
            QStringLiteral("os-wifi-test"), true);
        CHECK(activateArgs.contains(QStringLiteral("passwd-file")));
        CHECK(activateArgs.contains(QStringLiteral("/dev/stdin")));
        CHECK(os::shell::WifiService::wifiPasswordInput(QStringLiteral("sample-secret")) ==
              QByteArrayLiteral("802-11-wireless-security.psk:sample-secret\n"));
        CHECK(os::shell::WifiService::diagnoseNmcliFailure(QStringLiteral("Permission denied"))
                  .contains(QStringLiteral("Permission denied by NetworkManager")));
        CHECK(os::shell::WifiService::diagnoseNmcliFailure(QStringLiteral("Could not connect to D-Bus"))
                  .contains(QStringLiteral("D-Bus")));
        CHECK(os::shell::WifiService::diagnoseNmcliFailure(QString())
                  .contains(QStringLiteral("Check the service and permissions")));

        const QString savedOut = QStringLiteral("Nanba:802-11-wireless:wlan0\nWired connection 1:802-3-ethernet:eth0\n");
        const QVariantList saved = os::shell::WifiService::parseSavedConnectionsOutput(savedOut);
        CHECK(saved.size() == 1);
        CHECK(saved.at(0).toMap().value(QStringLiteral("name")).toString() == QStringLiteral("Nanba"));

        const QString scanOut = QStringLiteral(
            "*:Nanba:88:WPA2\n"
            " :Nanba:52:WPA2\n"
            " :GuestOpen:64:--\n"
            " :Home\\:5G:72:WPA2\n");
        const QSet<QString> savedSet{QStringLiteral("Nanba")};
        const QVariantList parsed = os::shell::WifiService::parseWifiScanOutput(scanOut, savedSet);
        CHECK(parsed.size() == 3);
        CHECK(parsed.at(0).toMap().value(QStringLiteral("ssid")).toString() == QStringLiteral("Nanba"));
        CHECK(parsed.at(0).toMap().value(QStringLiteral("inUse")).toBool());
        CHECK(parsed.at(0).toMap().value(QStringLiteral("saved")).toBool());
        CHECK(!parsed.at(1).toMap().value(QStringLiteral("secured")).toBool() || !parsed.at(2).toMap().value(QStringLiteral("secured")).toBool());

        os::shell::WifiService wifi;
        wifi.setProbeExternalToolsForTesting(false);
        ControlCenterController ccShared(nullptr, &battery, &notifications, &fileIndex);
        ccShared.setProbeExternalToolsForTesting(false);
        ccShared.setWifiService(&wifi);

        os::shell::WifiScanSnapshot snap;
        snap.serviceAvailable = true;
        snap.hardwareAvailable = true;
        snap.enabled = true;
        snap.connected = true;
        snap.connectedSsid = QStringLiteral("Nanba");
        snap.networks = parsed;
        wifi.applySnapshotForTesting(snap);

        CHECK(ccShared.wifiAvailable());
        CHECK(ccShared.wifiEnabled());
        CHECK(ccShared.wifiConnected());
        CHECK(ccShared.wifiSsid() == QStringLiteral("Nanba"));
        CHECK(ccShared.wifiNetworks().size() == 3);
    }

    std::cout << "test_control_center: all assertions passed\n";
    return 0;
}
