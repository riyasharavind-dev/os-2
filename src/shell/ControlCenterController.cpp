#include "ControlCenterController.hpp"

#include "BatteryMonitor.hpp"
#include "FileIndexService.hpp"
#include "NotificationManager.hpp"
#include "ShellController.hpp"
#include "WifiService.hpp"
#include "os/common/Logger.hpp"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QPixmap>
#include <QRegularExpression>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QVariantMap>

#include <algorithm>

namespace os::shell {

namespace {

QStringList defaultQuickActionIds() {
    return {
        QStringLiteral("wifi"),
        QStringLiteral("bluetooth"),
        QStringLiteral("airplane"),
        QStringLiteral("darkmode"),
        QStringLiteral("nightlight"),
        QStringLiteral("batterysaver"),
        QStringLiteral("dnd"),
        QStringLiteral("screenshot")
    };
}

QVariantMap makeActionDef(const QString& id,
                          const QString& label,
                          const QString& category,
                          const QString& icon,
                          bool expandable = false) {
    QVariantMap m;
    m.insert(QStringLiteral("id"), id);
    m.insert(QStringLiteral("label"), label);
    m.insert(QStringLiteral("category"), category);
    m.insert(QStringLiteral("icon"), icon);
    m.insert(QStringLiteral("expandable"), expandable);
    return m;
}

QString readTextFile(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    return QString::fromUtf8(f.readAll()).trimmed();
}

bool writeTextFile(const QString& path, const QString& value) {
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate)) {
        return false;
    }
    return f.write(value.toUtf8()) >= 0;
}

} // namespace

ControlCenterController::ControlCenterController(ShellController* shellController,
                                                 BatteryMonitor* batteryMonitor,
                                                 NotificationManager* notificationManager,
                                                 FileIndexService* fileIndexService,
                                                 QObject* parent)
    : QObject(parent),
      shellController_(shellController),
      batteryMonitor_(batteryMonitor),
      notificationManager_(notificationManager),
      fileIndexService_(fileIndexService) {
    const QString cfgDir = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) +
                           QStringLiteral("/os");
    settingsPath_ = cfgDir + QStringLiteral("/control-center.conf");
    loadPreferences();

    pollTimer_.setInterval(5000);
    connect(&pollTimer_, &QTimer::timeout, this, &ControlCenterController::refresh);
    pollTimer_.start();
}

ControlCenterController::~ControlCenterController() {
    pollTimer_.stop();
    if (recordingProcess_) {
        recordingProcess_->terminate();
        recordingProcess_->waitForFinished(1500);
        recordingProcess_->deleteLater();
        recordingProcess_ = nullptr;
    }
}

void ControlCenterController::setSettingsPathForTesting(const QString& path) {
    pollTimer_.stop();
    settingsPath_ = path;
    loadPreferences();
}

void ControlCenterController::setSysfsRootForTesting(const QString& root) {
    pollTimer_.stop();
    sysfsRoot_ = root;
    refresh();
}

bool ControlCenterController::hasExecutable(const QString& name) {
    return !QStandardPaths::findExecutable(name).isEmpty();
}

ControlCenterController::CommandResult ControlCenterController::runCommand(
    const QString& program,
    const QStringList& args,
    int timeoutMs) const {
    CommandResult res;
    if (!probeExternalTools_) {
        return res;
    }
    const QString exe = QStandardPaths::findExecutable(program);
    if (exe.isEmpty()) {
        return res;
    }
    QProcess proc;
    proc.start(exe, args);
    if (!proc.waitForStarted(1500)) {
        return res;
    }
    res.started = true;
    if (!proc.waitForFinished(timeoutMs)) {
        proc.kill();
        proc.waitForFinished(500);
        res.stderrText = QStringLiteral("Command timed out.");
        return res;
    }
    res.exitCode = proc.exitCode();
    res.stdoutText = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
    res.stderrText = QString::fromUtf8(proc.readAllStandardError()).trimmed();
    return res;
}

void ControlCenterController::setFeedback(const QString& message) {
    if (lastFeedback_ == message) {
        return;
    }
    lastFeedback_ = message;
    emit feedbackChanged();
}

void ControlCenterController::clearFeedback() {
    setFeedback(QString());
}

void ControlCenterController::loadPreferences() {
    QSettings settings(settingsPath_, QSettings::IniFormat);
    darkMode_ = settings.value(QStringLiteral("appearance/darkMode"), false).toBool();
    focusMode_ = settings.value(QStringLiteral("privacy/focusMode"), false).toBool();
    if (notificationManager_ && focusMode_) {
        notificationManager_->setDoNotDisturb(true);
    }

    const QStringList savedIds =
        settings.value(QStringLiteral("layout/activeActions")).toStringList();
    QStringList validIds;
    const QVariantList catalog = quickActionsCatalog();
    QStringList allIds;
    for (const QVariant& v : catalog) {
        allIds.append(v.toMap().value(QStringLiteral("id")).toString());
    }
    for (const QString& id : savedIds) {
        if (allIds.contains(id) && !validIds.contains(id)) {
            validIds.append(id);
        }
    }
    activeActionIds_ = validIds.isEmpty() ? defaultQuickActionIds() : validIds;
    emit darkModeChanged();
    emit layoutChanged();
}

void ControlCenterController::savePreferences() const {
    QDir().mkpath(QFileInfo(settingsPath_).absolutePath());
    QSettings settings(settingsPath_, QSettings::IniFormat);
    settings.setValue(QStringLiteral("appearance/darkMode"), darkMode_);
    settings.setValue(QStringLiteral("privacy/focusMode"), focusMode_);
    settings.setValue(QStringLiteral("layout/activeActions"), activeActionIds_);
    settings.sync();
}

void ControlCenterController::refresh() {
    probeConnectivity();
    probeDisplayAndSensors();
    probeAudioAndMedia();
    probePowerAndPrivacy();
    emit stateChanged();
}

void ControlCenterController::probeConnectivity() {
    // Ethernet via sysfs
    ethernetConnected_ = false;
    ethernetInterface_.clear();
    const QDir netDir(sysfsRoot_ + QStringLiteral("/class/net"));
    if (netDir.exists()) {
        const QStringList ifaces = netDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
        for (const QString& iface : ifaces) {
            if (iface == QStringLiteral("lo") || iface.startsWith(QStringLiteral("wl"))) {
                continue;
            }
            const QString state = readTextFile(netDir.filePath(iface) + QStringLiteral("/operstate"));
            if (state == QStringLiteral("up")) {
                ethernetConnected_ = true;
                ethernetInterface_ = iface;
                break;
            }
        }
    }

    // Wi-Fi / Hotspot / VPN via nmcli
    wifiAvailable_ = false;
    wifiEnabled_ = false;
    wifiConnected_ = false;
    wifiSsid_.clear();
    hotspotAvailable_ = false;
    hotspotActive_ = false;
    vpnAvailable_ = false;
    vpnActive_ = false;
    vpnName_.clear();

    if (wifiService_ && probeExternalTools_) {
        wifiService_->refresh();
        wifiAvailable_ = wifiService_->hardwareAvailable();
        wifiEnabled_ = wifiService_->enabled();
        wifiConnected_ = wifiService_->connected();
        wifiSsid_ = wifiService_->connectedSsid();
        wifiNetworks_ = wifiService_->networks();
        // WifiService does not report whether an active connection is an AP.
        // Do not expose a toggle whose active state cannot be verified.
        hotspotAvailable_ = false;
    } else if (probeExternalTools_ && hasExecutable(QStringLiteral("nmcli"))) {
        const auto devRes = runCommand(QStringLiteral("nmcli"),
                                       {QStringLiteral("-t"), QStringLiteral("-f"),
                                        QStringLiteral("DEVICE,TYPE,STATE,CONNECTION"),
                                        QStringLiteral("dev")});
        if (devRes.exitCode == 0) {
            for (const QString& line : devRes.stdoutText.split('\n', Qt::SkipEmptyParts)) {
                const QStringList cols = line.split(':');
                if (cols.size() >= 4 && cols[1] == QStringLiteral("wifi")) {
                    wifiAvailable_ = true;
                    if (cols[2] == QStringLiteral("connected")) {
                        wifiConnected_ = true;
                        wifiSsid_ = cols[3];
                    }
                }
            }
        }
        const auto radioRes = runCommand(QStringLiteral("nmcli"),
                                         {QStringLiteral("radio"), QStringLiteral("wifi")});
        if (radioRes.exitCode == 0) {
            wifiEnabled_ = (radioRes.stdoutText.compare(QStringLiteral("enabled"), Qt::CaseInsensitive) == 0);
        }

        const auto conRes = runCommand(QStringLiteral("nmcli"),
                                       {QStringLiteral("-t"), QStringLiteral("-f"),
                                        QStringLiteral("NAME,TYPE,STATE"),
                                        QStringLiteral("con"), QStringLiteral("show")});
        if (conRes.exitCode == 0) {
            for (const QString& line : conRes.stdoutText.split('\n', Qt::SkipEmptyParts)) {
                const QStringList cols = line.split(':');
                if (cols.size() >= 3) {
                    if (cols[1] == QStringLiteral("vpn") || cols[1] == QStringLiteral("wireguard")) {
                        vpnAvailable_ = true;
                        if (cols[2] == QStringLiteral("activated")) {
                            vpnActive_ = true;
                            vpnName_ = cols[0];
                        } else if (vpnName_.isEmpty()) {
                            vpnName_ = cols[0];
                        }
                    }
                }
            }
        }
    }

    // Bluetooth via sysfs + bluetoothctl
    const QDir btDir(sysfsRoot_ + QStringLiteral("/class/bluetooth"));
    bluetoothAvailable_ = btDir.exists() && !btDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot).isEmpty();
    bluetoothEnabled_ = false;
    if (bluetoothAvailable_ && probeExternalTools_ && hasExecutable(QStringLiteral("bluetoothctl"))) {
        const auto btShow = runCommand(QStringLiteral("bluetoothctl"), {QStringLiteral("show")});
        if (btShow.exitCode == 0) {
            bluetoothEnabled_ = btShow.stdoutText.contains(QStringLiteral("Powered: yes"));
        }
    }

    airplaneMode_ = (wifiAvailable_ || bluetoothAvailable_) && !wifiEnabled_ && !bluetoothEnabled_;
    castAvailable_ = probeExternalTools_ &&
                     (hasExecutable(QStringLiteral("gnome-network-displays")) ||
                      hasExecutable(QStringLiteral("miraclecast")));
    nearbySharingAvailable_ = probeExternalTools_ &&
                              (hasExecutable(QStringLiteral("kdeconnect-cli")) ||
                               hasExecutable(QStringLiteral("warpinator")));
}

void ControlCenterController::probeDisplayAndSensors() {
    // Hardware backlight via sysfs
    brightnessAvailable_ = false;
    backlightDevicePath_.clear();
    const QDir blDir(sysfsRoot_ + QStringLiteral("/class/backlight"));
    if (blDir.exists()) {
        const QStringList devs = blDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        if (!devs.isEmpty()) {
            const QString devPath = blDir.filePath(devs.first());
            bool okCur = false;
            bool okMax = false;
            const int cur = readTextFile(devPath + QStringLiteral("/brightness")).toInt(&okCur);
            const int maxVal = readTextFile(devPath + QStringLiteral("/max_brightness")).toInt(&okMax);
            if (okCur && okMax && maxVal > 0) {
                brightnessAvailable_ = true;
                backlightDevicePath_ = devPath;
                brightnessMax_ = maxVal;
                brightness_ = std::clamp(static_cast<int>(qRound((cur * 100.0) / maxVal)), 0, 100);
            }
        }
    }

    nightLightAvailable_ = probeExternalTools_ &&
                           (hasExecutable(QStringLiteral("gammastep")) ||
                            hasExecutable(QStringLiteral("redshift")) ||
                            hasExecutable(QStringLiteral("sct")));

    // Accelerometer sensor check for Auto Rotate
    autoRotateAvailable_ = false;
    const QDir iioDir(sysfsRoot_ + QStringLiteral("/bus/iio/devices"));
    if (iioDir.exists()) {
        for (const QString& dev : iioDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            if (QFile::exists(iioDir.filePath(dev) + QStringLiteral("/in_accel_x_raw")) ||
                QFile::exists(iioDir.filePath(dev) + QStringLiteral("/in_accel_scale"))) {
                autoRotateAvailable_ = true;
                break;
            }
        }
    }
}

void ControlCenterController::probeAudioAndMedia() {
    audioAvailable_ = false;
    micAvailable_ = false;
    audioOutputs_.clear();
    audioInputs_.clear();
    activeAudioOutput_.clear();
    activeAudioInput_.clear();

    if (probeExternalTools_ && hasExecutable(QStringLiteral("pactl"))) {
        const auto volRes = runCommand(QStringLiteral("pactl"),
                                       {QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")});
        if (volRes.exitCode == 0) {
            static const QRegularExpression pctRe(QStringLiteral("(\\d+)%"));
            const auto m = pctRe.match(volRes.stdoutText);
            if (m.hasMatch()) {
                audioAvailable_ = true;
                volume_ = std::clamp(m.captured(1).toInt(), 0, 100);
            }
        }
        const auto muteRes = runCommand(QStringLiteral("pactl"),
                                        {QStringLiteral("get-sink-mute"), QStringLiteral("@DEFAULT_SINK@")});
        if (muteRes.exitCode == 0) {
            muted_ = muteRes.stdoutText.contains(QStringLiteral("yes"), Qt::CaseInsensitive);
        }

        const auto srcMuteRes = runCommand(QStringLiteral("pactl"),
                                           {QStringLiteral("get-source-mute"), QStringLiteral("@DEFAULT_SOURCE@")});
        if (srcMuteRes.exitCode == 0) {
            micAvailable_ = true;
            micMuted_ = srcMuteRes.stdoutText.contains(QStringLiteral("yes"), Qt::CaseInsensitive);
        }

        const auto defSink = runCommand(QStringLiteral("pactl"), {QStringLiteral("get-default-sink")});
        if (defSink.exitCode == 0) activeAudioOutput_ = defSink.stdoutText;
        const auto sinks = runCommand(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("short"), QStringLiteral("sinks")});
        if (sinks.exitCode == 0) {
            for (const QString& line : sinks.stdoutText.split('\n', Qt::SkipEmptyParts)) {
                const QStringList cols = line.split('\t');
                if (cols.size() >= 2) {
                    QVariantMap d;
                    d.insert(QStringLiteral("name"), cols[1]);
                    d.insert(QStringLiteral("active"), cols[1] == activeAudioOutput_);
                    audioOutputs_.append(d);
                }
            }
        }

        const auto defSrc = runCommand(QStringLiteral("pactl"), {QStringLiteral("get-default-source")});
        if (defSrc.exitCode == 0) activeAudioInput_ = defSrc.stdoutText;
        const auto srcs = runCommand(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("short"), QStringLiteral("sources")});
        if (srcs.exitCode == 0) {
            for (const QString& line : srcs.stdoutText.split('\n', Qt::SkipEmptyParts)) {
                const QStringList cols = line.split('\t');
                if (cols.size() >= 2 && !cols[1].endsWith(QStringLiteral(".monitor"))) {
                    QVariantMap d;
                    d.insert(QStringLiteral("name"), cols[1]);
                    d.insert(QStringLiteral("active"), cols[1] == activeAudioInput_);
                    audioInputs_.append(d);
                }
            }
        }
    } else if (probeExternalTools_ && hasExecutable(QStringLiteral("wpctl"))) {
        const auto wpRes = runCommand(QStringLiteral("wpctl"),
                                      {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")});
        if (wpRes.exitCode == 0) {
            static const QRegularExpression wpRe(QStringLiteral("Volume:\\s*([0-9.]+)"));
            const auto m = wpRe.match(wpRes.stdoutText);
            if (m.hasMatch()) {
                audioAvailable_ = true;
                volume_ = std::clamp(static_cast<int>(qRound(m.captured(1).toDouble() * 100.0)), 0, 100);
                muted_ = wpRes.stdoutText.contains(QStringLiteral("[MUTED]"));
            }
        }
    }

    // MPRIS Media via playerctl
    mediaAvailable_ = false;
    mediaPlaying_ = false;
    mediaTitle_.clear();
    mediaArtist_.clear();
    if (probeExternalTools_ && hasExecutable(QStringLiteral("playerctl"))) {
        const auto st = runCommand(QStringLiteral("playerctl"), {QStringLiteral("status")});
        if (st.exitCode == 0 && !st.stdoutText.isEmpty()) {
            mediaAvailable_ = true;
            mediaPlaying_ = (st.stdoutText == QStringLiteral("Playing"));
            mediaTitle_ = runCommand(QStringLiteral("playerctl"),
                                     {QStringLiteral("metadata"), QStringLiteral("title")}).stdoutText;
            mediaArtist_ = runCommand(QStringLiteral("playerctl"),
                                      {QStringLiteral("metadata"), QStringLiteral("artist")}).stdoutText;
        }
    }
}

void ControlCenterController::probePowerAndPrivacy() {
    powerModeAvailable_ = false;
    if (probeExternalTools_ && hasExecutable(QStringLiteral("powerprofilesctl"))) {
        const auto res = runCommand(QStringLiteral("powerprofilesctl"), {QStringLiteral("get")});
        if (res.exitCode == 0 && !res.stdoutText.isEmpty()) {
            powerModeAvailable_ = true;
            powerMode_ = res.stdoutText;
        }
    }
    cameraAvailable_ = false;
    const QDir devDir(QStringLiteral("/dev"));
    if (devDir.exists()) {
        const QStringList videos = devDir.entryList({QStringLiteral("video*")}, QDir::System);
        cameraAvailable_ = !videos.isEmpty();
    }

    locationAvailable_ = probeExternalTools_ &&
                         (QFile::exists(QStringLiteral("/usr/libexec/geoclue")) ||
                          QFile::exists(QStringLiteral("/usr/lib/geoclue-2.0/geoclue")));

    recordingAvailable_ = probeExternalTools_ &&
                          (hasExecutable(QStringLiteral("wf-recorder")) ||
                           hasExecutable(QStringLiteral("ffmpeg")));
}

bool ControlCenterController::doNotDisturb() const {
    return notificationManager_ ? notificationManager_->doNotDisturb() : false;
}

void ControlCenterController::setWifiService(WifiService* wifiService) {
    if (wifiService_ == wifiService) {
        return;
    }
    if (wifiService_) {
        disconnect(wifiService_, nullptr, this, nullptr);
    }
    wifiService_ = wifiService;
    if (wifiService_) {
        connect(wifiService_, &WifiService::stateChanged, this, [this]() {
            wifiAvailable_ = wifiService_->hardwareAvailable();
            wifiEnabled_ = wifiService_->enabled();
            wifiConnected_ = wifiService_->connected();
            wifiSsid_ = wifiService_->connectedSsid();
            wifiNetworks_ = wifiService_->networks();
            hotspotAvailable_ = false;
            emit stateChanged();
        });
    }
}

bool ControlCenterController::wifiAvailable() const {
    return wifiService_ ? wifiService_->hardwareAvailable() : wifiAvailable_;
}

bool ControlCenterController::wifiEnabled() const {
    return wifiService_ ? wifiService_->enabled() : wifiEnabled_;
}

bool ControlCenterController::wifiConnected() const {
    return wifiService_ ? wifiService_->connected() : wifiConnected_;
}

QString ControlCenterController::wifiSsid() const {
    return wifiService_ ? wifiService_->connectedSsid() : wifiSsid_;
}

QVariantList ControlCenterController::wifiNetworks() const {
    return wifiService_ ? wifiService_->networks() : wifiNetworks_;
}

void ControlCenterController::setWifiEnabled(bool enabled) {
    if (wifiService_) {
        wifiService_->setWifiEnabled(enabled);
        return;
    }
    if (!wifiAvailable_) {
        setFeedback(QStringLiteral("Wi-Fi hardware is not available on this device."));
        return;
    }
    const auto res = runCommand(QStringLiteral("nmcli"),
                                {QStringLiteral("radio"), QStringLiteral("wifi"),
                                 enabled ? QStringLiteral("on") : QStringLiteral("off")});
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Failed to change Wi-Fi state: %1").arg(res.stderrText));
        return;
    }
    clearFeedback();
    refresh();
}

void ControlCenterController::refreshWifiNetworks() {
    if (wifiService_) {
        wifiService_->scanNetworks();
        return;
    }
    wifiNetworks_.clear();
    if (!wifiAvailable_ || !wifiEnabled_) {
        emit stateChanged();
        return;
    }
    const auto res = runCommand(QStringLiteral("nmcli"),
                                {QStringLiteral("-t"), QStringLiteral("-f"),
                                 QStringLiteral("IN-USE,SSID,SIGNAL,SECURITY"),
                                 QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("list")},
                                6000);
    if (res.exitCode == 0) {
        for (const QString& line : res.stdoutText.split('\n', Qt::SkipEmptyParts)) {
            const QStringList cols = line.split(':');
            if (cols.size() >= 4 && !cols[1].isEmpty()) {
                QVariantMap net;
                net.insert(QStringLiteral("inUse"), cols[0] == QStringLiteral("*"));
                net.insert(QStringLiteral("ssid"), cols[1]);
                net.insert(QStringLiteral("signal"), cols[2].toInt());
                net.insert(QStringLiteral("security"), cols[3]);
                wifiNetworks_.append(net);
            }
        }
    }
    emit stateChanged();
}

void ControlCenterController::connectWifi(const QString& ssid, const QString& password) {
    if (wifiService_) {
        wifiService_->connectToNetwork(ssid, password);
        return;
    }
    if (!password.isEmpty()) {
        setFeedback(QStringLiteral("Secure Wi-Fi connection is unavailable because the shared Wi-Fi service is not initialized."));
        return;
    }
    if (!wifiAvailable_ || ssid.trimmed().isEmpty()) {
        setFeedback(QStringLiteral("Wi-Fi is unavailable or SSID is empty."));
        return;
    }
    QStringList args{QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("connect"), ssid.trimmed()};
    if (!password.isEmpty()) {
        args << QStringLiteral("password") << password;
    }
    const auto res = runCommand(QStringLiteral("nmcli"), args, 10000);
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Wi-Fi connection failed: %1").arg(res.stderrText));
        return;
    }
    clearFeedback();
    refresh();
}

void ControlCenterController::setBluetoothEnabled(bool enabled) {
    if (!bluetoothAvailable_) {
        setFeedback(QStringLiteral("No Bluetooth adapter detected."));
        return;
    }
    const auto res = runCommand(QStringLiteral("bluetoothctl"),
                                {QStringLiteral("power"), enabled ? QStringLiteral("on") : QStringLiteral("off")});
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Failed to toggle Bluetooth: %1").arg(res.stderrText));
        return;
    }
    clearFeedback();
    refresh();
}

void ControlCenterController::refreshBluetoothDevices() {
    bluetoothDevices_.clear();
    if (!bluetoothAvailable_ || !bluetoothEnabled_) {
        emit stateChanged();
        return;
    }
    const auto res = runCommand(QStringLiteral("bluetoothctl"), {QStringLiteral("devices")});
    if (res.exitCode == 0) {
        for (const QString& line : res.stdoutText.split('\n', Qt::SkipEmptyParts)) {
            if (line.startsWith(QStringLiteral("Device "))) {
                const QString rest = line.mid(7);
                const int sp = rest.indexOf(' ');
                if (sp > 0) {
                    const QString mac = rest.left(sp);
                    const QString name = rest.mid(sp + 1);
                    const auto info = runCommand(QStringLiteral("bluetoothctl"), {QStringLiteral("info"), mac});
                    QVariantMap dev;
                    dev.insert(QStringLiteral("mac"), mac);
                    dev.insert(QStringLiteral("name"), name);
                    dev.insert(QStringLiteral("connected"), info.stdoutText.contains(QStringLiteral("Connected: yes")));
                    bluetoothDevices_.append(dev);
                }
            }
        }
    }
    emit stateChanged();
}

void ControlCenterController::connectBluetoothDevice(const QString& mac, bool connect) {
    if (!bluetoothAvailable_ || mac.trimmed().isEmpty()) {
        setFeedback(QStringLiteral("Bluetooth device unavailable."));
        return;
    }
    const auto res = runCommand(QStringLiteral("bluetoothctl"),
                                {connect ? QStringLiteral("connect") : QStringLiteral("disconnect"), mac.trimmed()},
                                8000);
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Bluetooth action failed: %1").arg(res.stderrText));
        return;
    }
    clearFeedback();
    refreshBluetoothDevices();
}

void ControlCenterController::setAirplaneMode(bool enabled) {
    if (!wifiAvailable_ && !bluetoothAvailable_) {
        setFeedback(QStringLiteral("No wireless radios detected for Airplane Mode."));
        return;
    }
    if (hasExecutable(QStringLiteral("nmcli"))) {
        runCommand(QStringLiteral("nmcli"),
                   {QStringLiteral("radio"), QStringLiteral("all"),
                    enabled ? QStringLiteral("off") : QStringLiteral("on")});
    }
    if (bluetoothAvailable_ && hasExecutable(QStringLiteral("bluetoothctl"))) {
        runCommand(QStringLiteral("bluetoothctl"),
                   {QStringLiteral("power"), enabled ? QStringLiteral("off") : QStringLiteral("on")});
    }
    clearFeedback();
    refresh();
}

void ControlCenterController::setHotspotActive(bool active) {
    if (!hotspotAvailable_) {
        setFeedback(QStringLiteral("Mobile Hotspot requires a Wi-Fi adapter and NetworkManager."));
        return;
    }
    const auto res = active
        ? runCommand(QStringLiteral("nmcli"), {QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("hotspot")}, 8000)
        : runCommand(QStringLiteral("nmcli"), {QStringLiteral("con"), QStringLiteral("down"), QStringLiteral("Hotspot")});
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Hotspot action failed: %1").arg(res.stderrText));
        return;
    }
    clearFeedback();
    refresh();
}

void ControlCenterController::toggleVpn() {
    if (!vpnAvailable_ || vpnName_.isEmpty()) {
        setFeedback(QStringLiteral("No VPN profile configured in NetworkManager."));
        return;
    }
    const auto res = runCommand(QStringLiteral("nmcli"),
                                {QStringLiteral("con"), vpnActive_ ? QStringLiteral("down") : QStringLiteral("up"), vpnName_},
                                8000);
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("VPN toggle failed: %1").arg(res.stderrText));
        return;
    }
    clearFeedback();
    refresh();
}

void ControlCenterController::triggerUnsupportedAction(const QString& label, const QString& reason) {
    setFeedback(QStringLiteral("%1 is unavailable: %2").arg(label, reason));
}

void ControlCenterController::setBrightness(int percent) {
    const int clamped = std::clamp(percent, 5, 100);
    if (!brightnessAvailable_ || backlightDevicePath_.isEmpty()) {
        setFeedback(QStringLiteral("Brightness control unavailable: no /sys/class/backlight device found."));
        return;
    }
    if (hasExecutable(QStringLiteral("brightnessctl"))) {
        const auto res = runCommand(QStringLiteral("brightnessctl"),
                                    {QStringLiteral("set"), QStringLiteral("%1%").arg(clamped)});
        if (res.exitCode == 0) {
            brightness_ = clamped;
            clearFeedback();
            emit stateChanged();
            return;
        }
    }
    const int rawVal = std::max(1, static_cast<int>(qRound((clamped / 100.0) * brightnessMax_)));
    if (!writeTextFile(backlightDevicePath_ + QStringLiteral("/brightness"), QString::number(rawVal))) {
        setFeedback(QStringLiteral("Permission denied writing backlight brightness."));
        return;
    }
    brightness_ = clamped;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setDarkMode(bool enabled) {
    if (darkMode_ == enabled) {
        return;
    }
    darkMode_ = enabled;
    savePreferences();
    if (probeExternalTools_ && hasExecutable(QStringLiteral("gsettings"))) {
        runCommand(QStringLiteral("gsettings"),
                   {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.interface"),
                    QStringLiteral("color-scheme"),
                    enabled ? QStringLiteral("prefer-dark") : QStringLiteral("default")});
    }
    clearFeedback();
    emit darkModeChanged();
    emit stateChanged();
}

void ControlCenterController::setNightLight(bool enabled) {
    if (!nightLightAvailable_) {
        setFeedback(QStringLiteral("Night Light unavailable: install gammastep, redshift, or sct."));
        return;
    }
    CommandResult result;
    if (hasExecutable(QStringLiteral("sct"))) {
        result = runCommand(QStringLiteral("sct"), {enabled ? QStringLiteral("4000") : QStringLiteral("6500")});
    } else if (hasExecutable(QStringLiteral("redshift"))) {
        result = runCommand(QStringLiteral("redshift"),
                            enabled ? QStringList{QStringLiteral("-O"), QStringLiteral("4000")}
                                    : QStringList{QStringLiteral("-x")});
    } else if (hasExecutable(QStringLiteral("gammastep"))) {
        result = runCommand(QStringLiteral("gammastep"),
                            enabled ? QStringList{QStringLiteral("-O"), QStringLiteral("4000")}
                                    : QStringList{QStringLiteral("-x")});
    } else {
        setFeedback(QStringLiteral("Night Light unavailable: install gammastep, redshift, or sct."));
        return;
    }
    if (!result.started || result.exitCode != 0) {
        setFeedback(QStringLiteral("Night Light action failed: %1").arg(result.stderrText));
        return;
    }
    nightLight_ = enabled;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setAutoRotate(bool enabled) {
    if (!autoRotateAvailable_) {
        setFeedback(QStringLiteral("Auto Rotate unavailable: no accelerometer sensor detected."));
        return;
    }
    autoRotate_ = enabled;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setVolume(int percent) {
    const int clamped = std::clamp(percent, 0, 100);
    if (!audioAvailable_) {
        setFeedback(QStringLiteral("Audio output unavailable: no PipeWire/PulseAudio sink found."));
        return;
    }
    if (hasExecutable(QStringLiteral("pactl"))) {
        const auto res = runCommand(QStringLiteral("pactl"),
                                    {QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"),
                                     QStringLiteral("%1%").arg(clamped)});
        if (res.exitCode != 0) {
            setFeedback(QStringLiteral("Failed to set volume: %1").arg(res.stderrText));
            return;
        }
    } else if (hasExecutable(QStringLiteral("wpctl"))) {
        runCommand(QStringLiteral("wpctl"),
                   {QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                    QString::number(clamped / 100.0, 'f', 2)});
    }
    volume_ = clamped;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setMuted(bool muted) {
    if (!audioAvailable_) {
        setFeedback(QStringLiteral("Audio output unavailable."));
        return;
    }
    if (hasExecutable(QStringLiteral("pactl"))) {
        runCommand(QStringLiteral("pactl"),
                   {QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"),
                    muted ? QStringLiteral("1") : QStringLiteral("0")});
    } else if (hasExecutable(QStringLiteral("wpctl"))) {
        runCommand(QStringLiteral("wpctl"),
                   {QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                    muted ? QStringLiteral("1") : QStringLiteral("0")});
    }
    muted_ = muted;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setMicMuted(bool muted) {
    if (!micAvailable_) {
        setFeedback(QStringLiteral("Microphone input unavailable."));
        return;
    }
    if (hasExecutable(QStringLiteral("pactl"))) {
        runCommand(QStringLiteral("pactl"),
                   {QStringLiteral("set-source-mute"), QStringLiteral("@DEFAULT_SOURCE@"),
                    muted ? QStringLiteral("1") : QStringLiteral("0")});
    }
    micMuted_ = muted;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::selectAudioOutput(const QString& name) {
    if (!audioAvailable_ || name.trimmed().isEmpty()) return;
    const auto res = runCommand(QStringLiteral("pactl"), {QStringLiteral("set-default-sink"), name.trimmed()});
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Failed to switch audio output."));
        return;
    }
    refresh();
}

void ControlCenterController::selectAudioInput(const QString& name) {
    if (!micAvailable_ || name.trimmed().isEmpty()) return;
    const auto res = runCommand(QStringLiteral("pactl"), {QStringLiteral("set-default-source"), name.trimmed()});
    if (res.exitCode != 0) {
        setFeedback(QStringLiteral("Failed to switch audio input."));
        return;
    }
    refresh();
}

void ControlCenterController::mediaPlayPause() {
    if (!mediaAvailable_) {
        setFeedback(QStringLiteral("No active media player detected."));
        return;
    }
    runCommand(QStringLiteral("playerctl"), {QStringLiteral("play-pause")});
    refresh();
}

void ControlCenterController::mediaNext() {
    if (!mediaAvailable_) return;
    runCommand(QStringLiteral("playerctl"), {QStringLiteral("next")});
    refresh();
}

void ControlCenterController::mediaPrevious() {
    if (!mediaAvailable_) return;
    runCommand(QStringLiteral("playerctl"), {QStringLiteral("previous")});
    refresh();
}

void ControlCenterController::setPowerMode(const QString& mode) {
    if (mode != QStringLiteral("power-saver") &&
        mode != QStringLiteral("balanced") &&
        mode != QStringLiteral("performance")) {
        return;
    }
    if (!powerModeAvailable_) {
        setFeedback(QStringLiteral("Power Mode unavailable: install power-profiles-daemon."));
        return;
    }
    if (hasExecutable(QStringLiteral("powerprofilesctl"))) {
        const auto res = runCommand(QStringLiteral("powerprofilesctl"), {QStringLiteral("set"), mode});
        if (res.exitCode != 0) {
            setFeedback(QStringLiteral("Failed to set power mode: %1").arg(res.stderrText));
            return;
        }
    }
    powerMode_ = mode;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setBatterySaver(bool enabled) {
    setPowerMode(enabled ? QStringLiteral("power-saver") : QStringLiteral("balanced"));
}

void ControlCenterController::setCameraPrivacy(bool enabled) {
    if (!cameraAvailable_) {
        setFeedback(QStringLiteral("No camera hardware detected."));
        return;
    }
    cameraPrivacy_ = enabled;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setDoNotDisturb(bool enabled) {
    if (notificationManager_) {
        notificationManager_->setDoNotDisturb(enabled);
    }
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::setFocusMode(bool enabled) {
    focusMode_ = enabled;
    if (notificationManager_) {
        notificationManager_->setDoNotDisturb(enabled);
    }
    savePreferences();
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::lockScreen() {
    if (shellController_) {
        QMetaObject::invokeMethod(shellController_, "lockScreen");
    }
}

QString ControlCenterController::captureScreenshot() {
    const QString outDir = fileIndexService_
        ? fileIndexService_->categoryDir(QStringLiteral("pictures"))
        : QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    QDir().mkpath(outDir);
    const QString filePath = QDir(outDir).filePath(
        QStringLiteral("Screenshot-%1.png").arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"))));

    bool saved = false;
    if (QScreen* screen = QGuiApplication::primaryScreen()) {
        const QPixmap pix = screen->grabWindow(0);
        if (!pix.isNull()) {
            saved = pix.save(filePath, "PNG");
        }
    }
    if (!saved && probeExternalTools_ && hasExecutable(QStringLiteral("grim"))) {
        saved = (runCommand(QStringLiteral("grim"), {filePath}).exitCode == 0);
    }
    if (!saved) {
        setFeedback(QStringLiteral("Screenshot failed: no active graphical screen capture available."));
        return {};
    }

    if (fileIndexService_) {
        fileIndexService_->refresh();
    }
    if (notificationManager_) {
        notificationManager_->notifyWithAction(
            QStringLiteral("Screenshot Saved"),
            QFileInfo(filePath).fileName(),
            QStringLiteral("CONTROL CENTER"),
            QStringLiteral("files"),
            QStringLiteral("pictures"));
    }
    clearFeedback();
    return filePath;
}

void ControlCenterController::toggleScreenRecording() {
    if (recording_ && recordingProcess_) {
        recordingProcess_->terminate();
        recordingProcess_->waitForFinished(2000);
        recordingProcess_->deleteLater();
        recordingProcess_ = nullptr;
        recording_ = false;
        if (fileIndexService_) {
            fileIndexService_->refresh();
        }
        if (notificationManager_ && !currentRecordingPath_.isEmpty()) {
            notificationManager_->notifyWithAction(
                QStringLiteral("Screen Recording Saved"),
                QFileInfo(currentRecordingPath_).fileName(),
                QStringLiteral("CONTROL CENTER"),
                QStringLiteral("files"),
                QStringLiteral("videos"));
        }
        emit stateChanged();
        return;
    }

    if (!recordingAvailable_) {
        setFeedback(QStringLiteral("Screen Recording unavailable: install wf-recorder or ffmpeg."));
        return;
    }

    const QString outDir = fileIndexService_
        ? fileIndexService_->categoryDir(QStringLiteral("videos"))
        : QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
    QDir().mkpath(outDir);
    currentRecordingPath_ = QDir(outDir).filePath(
        QStringLiteral("Recording-%1.mp4").arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"))));

    recordingProcess_ = new QProcess(this);
    if (hasExecutable(QStringLiteral("wf-recorder"))) {
        recordingProcess_->start(QStandardPaths::findExecutable(QStringLiteral("wf-recorder")),
                                 {QStringLiteral("-f"), currentRecordingPath_});
    } else {
        recordingProcess_->start(QStandardPaths::findExecutable(QStringLiteral("ffmpeg")),
                                 {QStringLiteral("-y"), QStringLiteral("-f"), QStringLiteral("x11grab"),
                                  QStringLiteral("-i"), qEnvironmentVariable("DISPLAY", QStringLiteral(":0")),
                                  currentRecordingPath_});
    }
    if (!recordingProcess_->waitForStarted(1500)) {
        recordingProcess_->deleteLater();
        recordingProcess_ = nullptr;
        setFeedback(QStringLiteral("Failed to start screen recording."));
        return;
    }
    recording_ = true;
    clearFeedback();
    emit stateChanged();
}

void ControlCenterController::requestOpenSettings(const QString& section) {
    emit openSettingsRequested(section);
}

void ControlCenterController::requestOpenNotifications() {
    emit openNotificationsRequested();
}

QVariantList ControlCenterController::quickActionsCatalog() const {
    return {
        makeActionDef(QStringLiteral("wifi"), QStringLiteral("Wi-Fi"), QStringLiteral("Connectivity"), QStringLiteral("wifi"), true),
        makeActionDef(QStringLiteral("bluetooth"), QStringLiteral("Bluetooth"), QStringLiteral("Connectivity"), QStringLiteral("bluetooth"), true),
        makeActionDef(QStringLiteral("airplane"), QStringLiteral("Airplane Mode"), QStringLiteral("Connectivity"), QStringLiteral("airplane")),
        makeActionDef(QStringLiteral("hotspot"), QStringLiteral("Hotspot"), QStringLiteral("Connectivity"), QStringLiteral("hotspot")),
        makeActionDef(QStringLiteral("vpn"), QStringLiteral("VPN"), QStringLiteral("Connectivity"), QStringLiteral("vpn")),
        makeActionDef(QStringLiteral("ethernet"), QStringLiteral("Ethernet"), QStringLiteral("Connectivity"), QStringLiteral("ethernet")),
        makeActionDef(QStringLiteral("cast"), QStringLiteral("Cast"), QStringLiteral("Connectivity"), QStringLiteral("cast")),
        makeActionDef(QStringLiteral("nearby"), QStringLiteral("Nearby Share"), QStringLiteral("Connectivity"), QStringLiteral("share")),
        makeActionDef(QStringLiteral("darkmode"), QStringLiteral("Dark Mode"), QStringLiteral("Display"), QStringLiteral("moon")),
        makeActionDef(QStringLiteral("nightlight"), QStringLiteral("Night Light"), QStringLiteral("Display"), QStringLiteral("sun")),
        makeActionDef(QStringLiteral("autorotate"), QStringLiteral("Auto Rotate"), QStringLiteral("Display"), QStringLiteral("rotate")),
        makeActionDef(QStringLiteral("audio"), QStringLiteral("Audio Devices"), QStringLiteral("Sound"), QStringLiteral("speaker"), true),
        makeActionDef(QStringLiteral("micmute"), QStringLiteral("Mic Mute"), QStringLiteral("Sound"), QStringLiteral("mic")),
        makeActionDef(QStringLiteral("batterysaver"), QStringLiteral("Battery Saver"), QStringLiteral("Power"), QStringLiteral("battery"), true),
        makeActionDef(QStringLiteral("powermode"), QStringLiteral("Power Mode"), QStringLiteral("Power"), QStringLiteral("bolt"), true),
        makeActionDef(QStringLiteral("cameraprivacy"), QStringLiteral("Camera Privacy"), QStringLiteral("Privacy"), QStringLiteral("camera")),
        makeActionDef(QStringLiteral("location"), QStringLiteral("Location"), QStringLiteral("Privacy"), QStringLiteral("pin")),
        makeActionDef(QStringLiteral("dnd"), QStringLiteral("Do Not Disturb"), QStringLiteral("Privacy"), QStringLiteral("bell")),
        makeActionDef(QStringLiteral("focus"), QStringLiteral("Focus Mode"), QStringLiteral("Privacy"), QStringLiteral("focus")),
        makeActionDef(QStringLiteral("lock"), QStringLiteral("Lock Screen"), QStringLiteral("Privacy"), QStringLiteral("lock")),
        makeActionDef(QStringLiteral("screenshot"), QStringLiteral("Screenshot"), QStringLiteral("Tools"), QStringLiteral("screenshot")),
        makeActionDef(QStringLiteral("recording"), QStringLiteral("Screen Record"), QStringLiteral("Tools"), QStringLiteral("record")),
        makeActionDef(QStringLiteral("displaysettings"), QStringLiteral("Display"), QStringLiteral("Tools"), QStringLiteral("display")),
        makeActionDef(QStringLiteral("keyboard"), QStringLiteral("Keyboard"), QStringLiteral("Tools"), QStringLiteral("keyboard")),
        makeActionDef(QStringLiteral("accessibility"), QStringLiteral("Accessibility"), QStringLiteral("Tools"), QStringLiteral("accessibility")),
        makeActionDef(QStringLiteral("notifications"), QStringLiteral("Notifications"), QStringLiteral("Tools"), QStringLiteral("notifications"))
    };
}

QVariantList ControlCenterController::activeActions() const {
    const QVariantList catalog = quickActionsCatalog();
    QVariantList result;
    for (const QString& id : activeActionIds_) {
        for (const QVariant& item : catalog) {
            const QVariantMap map = item.toMap();
            if (map.value(QStringLiteral("id")).toString() == id) {
                result.append(map);
                break;
            }
        }
    }
    return result;
}

void ControlCenterController::addQuickAction(const QString& id) {
    if (activeActionIds_.contains(id)) {
        return;
    }
    const QVariantList catalog = quickActionsCatalog();
    bool exists = false;
    for (const QVariant& item : catalog) {
        if (item.toMap().value(QStringLiteral("id")).toString() == id) {
            exists = true;
            break;
        }
    }
    if (!exists) {
        return;
    }
    activeActionIds_.append(id);
    savePreferences();
    emit layoutChanged();
}

void ControlCenterController::removeQuickAction(const QString& id) {
    if (activeActionIds_.removeAll(id) > 0) {
        savePreferences();
        emit layoutChanged();
    }
}

void ControlCenterController::moveQuickAction(int fromIndex, int toIndex) {
    if (fromIndex < 0 || fromIndex >= activeActionIds_.size() ||
        toIndex < 0 || toIndex >= activeActionIds_.size() ||
        fromIndex == toIndex) {
        return;
    }
    activeActionIds_.move(fromIndex, toIndex);
    savePreferences();
    emit layoutChanged();
}

void ControlCenterController::resetQuickActions() {
    activeActionIds_ = defaultQuickActionIds();
    savePreferences();
    emit layoutChanged();
}

} // namespace os::shell
