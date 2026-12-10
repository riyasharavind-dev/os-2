#include "WifiService.hpp"

#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QtConcurrent/QtConcurrentRun>
#include <algorithm>
#include <utility>

namespace os::shell {

namespace {

struct CmdOutput {
    int exitCode = -1;
    QString stdoutText;
    QString stderrText;
};

CmdOutput runNmcli(const QStringList& args, int timeoutMs = 6000, const QByteArray& input = {}) {
    CmdOutput out;
    QProcess proc;
    proc.start(QStandardPaths::findExecutable(QStringLiteral("nmcli")), args);
    if (!proc.waitForStarted(2000)) {
        out.stderrText = QStringLiteral("Failed to launch nmcli.");
        return out;
    }
    if (!input.isEmpty()) {
        proc.write(input);
    }
    proc.closeWriteChannel();
    if (!proc.waitForFinished(timeoutMs)) {
        proc.kill();
        proc.waitForFinished(500);
        out.stderrText = QStringLiteral("nmcli timed out.");
        return out;
    }
    out.exitCode = proc.exitCode();
    out.stdoutText = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
    out.stderrText = QString::fromUtf8(proc.readAllStandardError()).trimmed();
    return out;
}

bool hasNmcli() {
    return !QStandardPaths::findExecutable(QStringLiteral("nmcli")).isEmpty();
}

QString networkManagerServiceState() {
    const QString systemctl = QStandardPaths::findExecutable(QStringLiteral("systemctl"));
    if (systemctl.isEmpty()) {
        return QStringLiteral("unknown");
    }
    QProcess proc;
    proc.start(systemctl, {QStringLiteral("is-active"), QStringLiteral("NetworkManager.service")});
    if (!proc.waitForStarted(1000) || !proc.waitForFinished(2500)) {
        proc.kill();
        proc.waitForFinished(250);
        return QStringLiteral("unknown");
    }
    return QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
}

} // namespace

WifiService::WifiService(QObject* parent)
    : QObject(parent) {
    connect(&scanWatcher_, &QFutureWatcher<WifiScanSnapshot>::finished, this, [this]() {
        scanInFlight_ = false;
        const WifiScanSnapshot result = scanWatcher_.result();
        const bool currentResult = scanGeneration_ == stateGeneration_;
        if (currentResult) {
            snapshot_ = result;
            if (!snapshot_.errorMessage.isEmpty() && errorMessage_.isEmpty()) {
                errorMessage_ = snapshot_.errorMessage;
            }
        }
        scanning_ = false;
        if (probePending_) {
            const bool rescan = pendingRescan_;
            probePending_ = false;
            pendingRescan_ = false;
            requestProbe(rescan);
            return;
        }
        emit stateChanged();
    });

    connect(&opWatcher_, &QFutureWatcher<WifiOpResult>::finished, this, [this]() {
        operationInFlight_ = false;
        const WifiOpResult res = opWatcher_.result();
        const QString targetSsid = connectingSsid_;
        connecting_ = false;
        connectingSsid_.clear();
        if (res.ok) {
            errorMessage_.clear();
            if (!targetSsid.isEmpty()) {
                emit connectionSucceeded(targetSsid);
            }
        } else {
            errorMessage_ = res.message;
            emit connectionFailed(res.message);
        }
        emit stateChanged();
        refresh();
    });
}

WifiService::~WifiService() {
    if (scanWatcher_.isRunning()) {
        scanWatcher_.waitForFinished();
    }
    if (opWatcher_.isRunning()) {
        opWatcher_.waitForFinished();
    }
}

void WifiService::applySnapshotForTesting(const WifiScanSnapshot& snap) {
    ++stateGeneration_;
    snapshot_ = snap;
    errorMessage_ = snap.errorMessage;
    scanning_ = false;
    connecting_ = false;
    emit stateChanged();
}

void WifiService::setActivityForTesting(bool scanning, bool connecting, const QString& ssid) {
    scanning_ = scanning;
    connecting_ = connecting;
    connectingSsid_ = connecting ? ssid : QString();
    emit stateChanged();
}

QString WifiService::statusText() const {
    if (!snapshot_.serviceAvailable) {
        return QStringLiteral("NetworkManager unavailable");
    }
    if (!snapshot_.hardwareAvailable) {
        return QStringLiteral("No Wi-Fi adapter detected");
    }
    if (connecting_ && !connectingSsid_.isEmpty()) {
        return QStringLiteral("Connecting to %1...").arg(connectingSsid_);
    }
    if (!snapshot_.enabled) {
        return QStringLiteral("Wi-Fi is turned off");
    }
    if (scanning_) {
        return QStringLiteral("Scanning for networks...");
    }
    if (snapshot_.connected && !snapshot_.connectedSsid.isEmpty()) {
        return QStringLiteral("Connected to %1").arg(snapshot_.connectedSsid);
    }
    if (snapshot_.connected) {
        return QStringLiteral("Connected to Wi-Fi");
    }
    if (!snapshot_.networks.isEmpty()) {
        return QStringLiteral("%1 Wi-Fi networks available").arg(snapshot_.networks.size());
    }
    return QStringLiteral("Not connected");
}

QStringList WifiService::wifiConnectArguments(const QString& ssid, const QString& profileName, bool secured) {
    QStringList args{QStringLiteral("connection"), QStringLiteral("add"), QStringLiteral("save"),
                     QStringLiteral("no"), QStringLiteral("type"), QStringLiteral("wifi"),
                     QStringLiteral("con-name"), profileName, QStringLiteral("ssid"), ssid};
    if (secured) {
        args << QStringLiteral("wifi-sec.key-mgmt") << QStringLiteral("wpa-psk");
    }
    return args;
}

QStringList WifiService::wifiActivateArguments(const QString& profileName, bool secured) {
    QStringList args{QStringLiteral("connection"), QStringLiteral("up"), QStringLiteral("id"), profileName};
    if (secured) {
        args << QStringLiteral("passwd-file") << QStringLiteral("/dev/stdin");
    }
    return args;
}

QByteArray WifiService::wifiPasswordInput(const QString& password) {
    QByteArray input = QByteArrayLiteral("802-11-wireless-security.psk:");
    input.append(password.toUtf8());
    input.append('\n');
    return input;
}

QString WifiService::diagnoseNmcliFailure(const QString& message) {
    const QString lower = message.toLower();
    if (lower.contains(QStringLiteral("secrets were required")) ||
        lower.contains(QStringLiteral("secrets were not provided")) ||
        lower.contains(QStringLiteral("invalid password")) ||
        lower.contains(QStringLiteral("wrong password")) ||
        lower.contains(QStringLiteral("authentication failed")) ||
        lower.contains(QStringLiteral("802.1x"))) {
        return QStringLiteral("Authentication failed. Check the Wi-Fi password or network credentials, then try again.");
    }
    if (lower.contains(QStringLiteral("not authorized")) ||
        lower.contains(QStringLiteral("permission denied")) ||
        lower.contains(QStringLiteral("not permitted"))) {
        return QStringLiteral("Permission denied by NetworkManager. Check the active login session and NetworkManager polkit permissions.");
    }
    if (lower.contains(QStringLiteral("could not connect")) ||
        lower.contains(QStringLiteral("failed to connect to bus")) ||
        lower.contains(QStringLiteral("no such file or directory"))) {
        return QStringLiteral("NetworkManager could not be reached over D-Bus. Check that NetworkManager.service and the system D-Bus are running.");
    }
    return message.trimmed().isEmpty() ? QStringLiteral("NetworkManager command failed. Check the service and permissions.") : message.trimmed();
}

QStringList WifiService::splitNmcliEscapedLine(const QString& line) {
    QStringList fields;
    QString current;
    bool escaped = false;
    for (int i = 0; i < line.size(); ++i) {
        const QChar ch = line.at(i);
        if (escaped) {
            current.append(ch);
            escaped = false;
        } else if (ch == QLatin1Char('\\')) {
            escaped = true;
        } else if (ch == QLatin1Char(':')) {
            fields.append(current);
            current.clear();
        } else {
            current.append(ch);
        }
    }
    fields.append(current);
    return fields;
}

WifiDeviceInfo WifiService::parseWifiDeviceStatusOutput(const QString& output) {
    WifiDeviceInfo firstWifiDevice;
    for (const QString& line : output.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList cols = splitNmcliEscapedLine(line);
        if (cols.size() >= 3 && cols.at(1).trimmed() == QStringLiteral("wifi")) {
            const WifiDeviceInfo candidate{true, cols.at(0).trimmed(), cols.at(2).trimmed()};
            if (candidate.state.startsWith(QStringLiteral("connected"), Qt::CaseInsensitive)) {
                return candidate;
            }
            if (!firstWifiDevice.available) {
                firstWifiDevice = candidate;
            }
        }
    }
    return firstWifiDevice;
}

WifiDeviceInfo WifiService::selectWifiDevice(const QString& nmcliOutput,
                                             const QStringList& sysfsWirelessInterfaces) {
    const WifiDeviceInfo networkManagerDevice = parseWifiDeviceStatusOutput(nmcliOutput);
    if (networkManagerDevice.available) {
        return networkManagerDevice;
    }
    if (!sysfsWirelessInterfaces.isEmpty()) {
        return {true, sysfsWirelessInterfaces.first(), QStringLiteral("unmanaged")};
    }
    return {};
}

void WifiService::applyWifiScanResults(WifiScanSnapshot& snapshot,
                                      const QString& output,
                                      const QSet<QString>& savedNames) {
    snapshot.connectedSsid.clear();
    snapshot.connectedSignal = 0;
    snapshot.connectedSecurity.clear();
    snapshot.networks = parseWifiScanOutput(output, savedNames);
    for (const QVariant& value : snapshot.networks) {
        const QVariantMap network = value.toMap();
        if (!network.value(QStringLiteral("inUse")).toBool()) {
            continue;
        }
        snapshot.connected = true;
        snapshot.connectedSsid = network.value(QStringLiteral("ssid")).toString();
        snapshot.connectedSignal = network.value(QStringLiteral("signal")).toInt();
        snapshot.connectedSecurity = network.value(QStringLiteral("security")).toString();
        break;
    }
}

QVariantList WifiService::parseSavedConnectionsOutput(const QString& output) {
    QVariantList list;
    for (const QString& line : output.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList cols = splitNmcliEscapedLine(line);
        if (cols.size() >= 2 && cols.at(1) == QStringLiteral("802-11-wireless")) {
            const QString device = cols.value(2).trimmed();
            list.append(QVariantMap{
                {QStringLiteral("name"), cols.at(0)},
                {QStringLiteral("active"), !device.isEmpty() && device != QStringLiteral("--")}
            });
        }
    }
    return list;
}

QVariantList WifiService::parseWifiScanOutput(const QString& output, const QSet<QString>& savedNames) {
    QMap<QString, QVariantMap> deduped;
    for (const QString& line : output.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList cols = splitNmcliEscapedLine(line);
        if (cols.size() < 4) {
            continue;
        }
        const bool inUse = (cols.at(0).trimmed() == QStringLiteral("*"));
        const QString ssid = cols.at(1).trimmed();
        if (ssid.isEmpty() || ssid == QStringLiteral("--")) {
            continue;
        }
        const int signal = qBound(0, cols.at(2).toInt(), 100);
        const QString sec = cols.at(3).trimmed();
        const bool secured = !sec.isEmpty() && sec != QStringLiteral("--") &&
                             !sec.contains(QStringLiteral("none"), Qt::CaseInsensitive);

        if (deduped.contains(ssid)) {
            const QVariantMap existing = deduped.value(ssid);
            const bool existingInUse = existing.value(QStringLiteral("inUse")).toBool();
            const int existingSig = existing.value(QStringLiteral("signal")).toInt();
            if (existingInUse || (!inUse && existingSig >= signal)) {
                continue;
            }
        }

        deduped.insert(ssid, QVariantMap{
            {QStringLiteral("ssid"), ssid},
            {QStringLiteral("signal"), signal},
            {QStringLiteral("security"), secured ? sec : QStringLiteral("Open")},
            {QStringLiteral("secured"), secured},
            {QStringLiteral("inUse"), inUse},
            {QStringLiteral("saved"), savedNames.contains(ssid)}
        });
    }

    QVariantList result;
    result.reserve(deduped.size());
    for (auto it = deduped.cbegin(); it != deduped.cend(); ++it) {
        result.append(it.value());
    }
    std::sort(result.begin(), result.end(), [](const QVariant& va, const QVariant& vb) {
        const QVariantMap a = va.toMap();
        const QVariantMap b = vb.toMap();
        const bool ia = a.value(QStringLiteral("inUse")).toBool();
        const bool ib = b.value(QStringLiteral("inUse")).toBool();
        if (ia != ib) return ia;
        const int sa = a.value(QStringLiteral("signal")).toInt();
        const int sb = b.value(QStringLiteral("signal")).toInt();
        if (sa != sb) return sa > sb;
        return a.value(QStringLiteral("ssid")).toString().toLower() <
               b.value(QStringLiteral("ssid")).toString().toLower();
    });
    return result;
}

bool WifiService::isValidSsid(const QString& ssid) {
    const QString trimmed = ssid.trimmed();
    if (trimmed.isEmpty() || trimmed.toUtf8().size() > 32) {
        return false;
    }
    for (const QChar ch : trimmed) {
        if (ch.unicode() < 0x20) {
            return false;
        }
    }
    return true;
}

WifiScanSnapshot WifiService::probeSystemState(bool triggerRescan) {
    WifiScanSnapshot snap;
    QStringList sysfsWirelessInterfaces;
    QDir netDir(QStringLiteral("/sys/class/net"));
    for (const QString& iface : netDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (QFileInfo(QStringLiteral("/sys/class/net/%1/wireless").arg(iface)).exists()) {
            sysfsWirelessInterfaces.append(iface);
        }
    }

    auto applyAdapter = [&snap](const WifiDeviceInfo& adapter) {
        if (!adapter.available) {
            return;
        }
        snap.hardwareAvailable = true;
        snap.interfaceName = adapter.interfaceName;
        const QFileInfo driverInfo(QStringLiteral("/sys/class/net/%1/device/driver").arg(snap.interfaceName));
        snap.driverName = QFileInfo(driverInfo.symLinkTarget()).fileName();
        if (snap.driverName.isEmpty()) {
            snap.errorMessage = QStringLiteral("Wireless adapter %1 is present, but its kernel driver could not be identified. Check the driver and firmware.")
                                    .arg(snap.interfaceName);
        }
        snap.connected = adapter.state.startsWith(QStringLiteral("connected"), Qt::CaseInsensitive);
    };

    applyAdapter(selectWifiDevice(QString(), sysfsWirelessInterfaces));
    if (!hasNmcli()) {
        snap.serviceAvailable = false;
        snap.errorMessage = QStringLiteral("NetworkManager is not installed (nmcli is missing). Install the network-manager package.");
        return snap;
    }

    const CmdOutput statusRes = runNmcli({QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("STATE"), QStringLiteral("general")});
    if (statusRes.exitCode != 0) {
        snap.serviceAvailable = false;
        const QString state = networkManagerServiceState();
        if (state == QStringLiteral("inactive") || state == QStringLiteral("failed")) {
            snap.errorMessage = QStringLiteral("NetworkManager.service is %1. Start it with 'sudo systemctl enable --now NetworkManager.service'.").arg(state);
        } else if (state == QStringLiteral("unknown") || state == QStringLiteral("not-found")) {
            snap.errorMessage = QStringLiteral("NetworkManager.service is unavailable. Install the network-manager package and enable the service.");
        } else {
            const QString detail = statusRes.stderrText.isEmpty() ? statusRes.stdoutText : statusRes.stderrText;
            snap.errorMessage = diagnoseNmcliFailure(detail);
        }
        return snap;
    }
    snap.serviceAvailable = true;

    const CmdOutput devRes = runNmcli({
        QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("DEVICE,TYPE,STATE,CONNECTION"), QStringLiteral("dev")
    });
    if (devRes.exitCode == 0) {
        applyAdapter(selectWifiDevice(devRes.stdoutText, sysfsWirelessInterfaces));
    }

    const CmdOutput radioRes = runNmcli({QStringLiteral("radio"), QStringLiteral("wifi")});
    if (radioRes.exitCode == 0) {
        snap.enabled = (radioRes.stdoutText.compare(QStringLiteral("enabled"), Qt::CaseInsensitive) == 0);
    }

    const CmdOutput conRes = runNmcli({
        QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("NAME,TYPE,DEVICE"), QStringLiteral("connection"), QStringLiteral("show")
    });
    QSet<QString> savedNames;
    if (conRes.exitCode == 0) {
        snap.savedNetworks = parseSavedConnectionsOutput(conRes.stdoutText);
        for (const QVariant& v : snap.savedNetworks) {
            savedNames.insert(v.toMap().value(QStringLiteral("name")).toString());
        }
    }

    if (snap.hardwareAvailable && !snap.interfaceName.isEmpty()) {
        const CmdOutput infoRes = runNmcli({
            QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("GENERAL.HWADDR,IP4.ADDRESS"),
            QStringLiteral("dev"), QStringLiteral("show"), snap.interfaceName
        });
        if (infoRes.exitCode == 0) {
            for (const QString& line : infoRes.stdoutText.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                if (line.startsWith(QStringLiteral("GENERAL.HWADDR:"))) {
                    snap.macAddress = line.mid(15).trimmed();
                } else if (line.startsWith(QStringLiteral("IP4.ADDRESS")) && snap.ipAddress.isEmpty()) {
                    const int colon = line.indexOf(QLatin1Char(':'));
                    if (colon >= 0) {
                        snap.ipAddress = line.mid(colon + 1).trimmed();
                    }
                }
            }
        }
    }

    if (snap.hardwareAvailable && snap.enabled) {
        QStringList args{
            QStringLiteral("-t"), QStringLiteral("-f"),
            QStringLiteral("IN-USE,SSID,SIGNAL,SECURITY"),
            QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("list"),
            QStringLiteral("ifname"), snap.interfaceName
        };
        if (triggerRescan) {
            args << QStringLiteral("--rescan") << QStringLiteral("yes");
        }
        const CmdOutput listRes = runNmcli(args, triggerRescan ? 10000 : 5000);
        if (listRes.exitCode == 0) {
            applyWifiScanResults(snap, listRes.stdoutText, savedNames);
        } else {
            snap.errorMessage = diagnoseNmcliFailure(listRes.stderrText.isEmpty() ? listRes.stdoutText : listRes.stderrText);
        }
    }

    return snap;
}

void WifiService::refresh() {
    requestProbe(false);
}

void WifiService::scanNetworks() {
    errorMessage_.clear();
    requestProbe(true);
}

void WifiService::requestProbe(bool triggerRescan) {
    if (!probeExternalTools_ && !scanProbeForTesting_) {
        return;
    }
    if (operationInFlight_ || scanInFlight_) {
        ++stateGeneration_;
        probePending_ = true;
        pendingRescan_ = pendingRescan_ || triggerRescan;
        return;
    }

    const bool shouldRescan = triggerRescan || pendingRescan_;
    pendingRescan_ = false;
    probePending_ = false;
    scanning_ = true;
    scanGeneration_ = stateGeneration_;
    emit stateChanged();

    const ScanProbeForTesting probe = scanProbeForTesting_;
    scanInFlight_ = true;
    scanWatcher_.setFuture(QtConcurrent::run([probe, shouldRescan]() {
        return probe ? probe(shouldRescan) : probeSystemState(shouldRescan);
    }));
}

void WifiService::startOperation(const QString& operation,
                                 const QString& target,
                                 std::function<WifiOpResult()> worker) {
    const OperationHandlerForTesting handler = operationHandlerForTesting_;
    const QString operationName = operation;
    const QString operationTarget = target;
    ++stateGeneration_;
    operationInFlight_ = true;
    opWatcher_.setFuture(QtConcurrent::run([handler, operationName, operationTarget,
                                            worker = std::move(worker)]() mutable {
        return handler ? handler(operationName, operationTarget) : worker();
    }));
}

void WifiService::setWifiEnabled(bool enabled) {
    if (!snapshot_.serviceAvailable || !snapshot_.hardwareAvailable) {
        errorMessage_ = snapshot_.serviceAvailable
            ? QStringLiteral("Wi-Fi hardware is not available on this device.")
            : QStringLiteral("NetworkManager service is unavailable.");
        emit stateChanged();
        return;
    }
    if ((!probeExternalTools_ && !operationHandlerForTesting_) || operationInFlight_) {
        return;
    }
    errorMessage_.clear();
    connecting_ = true;
    connectingSsid_.clear();
    emit stateChanged();

    startOperation(QStringLiteral("radio"), enabled ? QStringLiteral("on") : QStringLiteral("off"), [enabled]() -> WifiOpResult {
        const CmdOutput res = runNmcli({
            QStringLiteral("radio"), QStringLiteral("wifi"),
            enabled ? QStringLiteral("on") : QStringLiteral("off")
        });
        if (res.exitCode != 0) {
            return {false, WifiService::diagnoseNmcliFailure(res.stderrText.isEmpty() ? QStringLiteral("Failed to toggle Wi-Fi radio.") : res.stderrText)};
        }
        return {true, {}};
    });
}

void WifiService::connectToNetwork(const QString& ssid, QString password) {
    if (!snapshot_.serviceAvailable || !snapshot_.hardwareAvailable) {
        errorMessage_ = QStringLiteral("Wi-Fi hardware or NetworkManager is unavailable.");
        emit connectionFailed(errorMessage_);
        emit stateChanged();
        return;
    }
    if (!isValidSsid(ssid)) {
        errorMessage_ = QStringLiteral("Invalid Wi-Fi network name (SSID).");
        emit connectionFailed(errorMessage_);
        emit stateChanged();
        return;
    }
    if ((!probeExternalTools_ && !operationHandlerForTesting_) || operationInFlight_) {
        return;
    }

    const QString cleanSsid = ssid.trimmed();
    errorMessage_.clear();
    connecting_ = true;
    connectingSsid_ = cleanSsid;
    emit stateChanged();

    // The shell never puts a Wi-Fi password in argv or writes one to disk.
    startOperation(QStringLiteral("connect"), cleanSsid, [cleanSsid, password = std::move(password)]() mutable -> WifiOpResult {
        CmdOutput res;
        if (password.isEmpty()) {
            // Reuse an existing NetworkManager profile (or connect to an open AP).
            res = runNmcli({QStringLiteral("dev"), QStringLiteral("wifi"),
                            QStringLiteral("connect"), cleanSsid}, 15000);
        } else {
            const QString profileName = cleanSsid;
            const CmdOutput addRes = runNmcli(
                WifiService::wifiConnectArguments(cleanSsid, profileName, true), 6000);
            if (addRes.exitCode != 0) {
                password.fill(QChar(0));
                const QString detail = addRes.stderrText.isEmpty() ? addRes.stdoutText : addRes.stderrText;
                return {false, WifiService::diagnoseNmcliFailure(detail)};
            }

            QByteArray secretInput = WifiService::wifiPasswordInput(password);
            password.fill(QChar(0));
            res = runNmcli(WifiService::wifiActivateArguments(profileName, true), 90000, secretInput);
            secretInput.fill('\0');
            if (res.exitCode != 0) {
                runNmcli({QStringLiteral("connection"), QStringLiteral("delete"),
                          QStringLiteral("id"), profileName}, 5000);
            }
        }
        if (res.exitCode != 0) {
            QString msg = WifiService::diagnoseNmcliFailure(res.stderrText.isEmpty() ? res.stdoutText : res.stderrText);
            if (msg.isEmpty()) {
                msg = QStringLiteral("Failed to connect to %1.").arg(cleanSsid);
            }
            return {false, msg};
        }
        return {true, QStringLiteral("Connected to %1").arg(cleanSsid)};
    });
}

void WifiService::disconnectCurrent() {
    if (!snapshot_.hardwareAvailable || snapshot_.interfaceName.isEmpty()) {
        errorMessage_ = QStringLiteral("No active Wi-Fi interface to disconnect.");
        emit stateChanged();
        return;
    }
    if ((!probeExternalTools_ && !operationHandlerForTesting_) || operationInFlight_) {
        return;
    }
    errorMessage_.clear();
    connecting_ = true;
    connectingSsid_.clear();
    emit stateChanged();

    const QString iface = snapshot_.interfaceName;
    startOperation(QStringLiteral("disconnect"), iface, [iface]() -> WifiOpResult {
        const CmdOutput res = runNmcli({QStringLiteral("dev"), QStringLiteral("disconnect"), iface}, 8000);
        if (res.exitCode != 0) {
            return {false, WifiService::diagnoseNmcliFailure(res.stderrText.isEmpty() ? QStringLiteral("Failed to disconnect Wi-Fi.") : res.stderrText)};
        }
        return {true, {}};
    });
}

void WifiService::forgetNetwork(const QString& name) {
    if (name.trimmed().isEmpty() || (!probeExternalTools_ && !operationHandlerForTesting_) || operationInFlight_) {
        return;
    }
    errorMessage_.clear();
    connecting_ = true;
    connectingSsid_.clear();
    emit stateChanged();

    const QString cleanName = name.trimmed();
    startOperation(QStringLiteral("forget"), cleanName, [cleanName]() -> WifiOpResult {
        const CmdOutput res = runNmcli({QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), cleanName}, 8000);
        if (res.exitCode != 0) {
            return {false, WifiService::diagnoseNmcliFailure(res.stderrText.isEmpty() ? QStringLiteral("Failed to forget network.") : res.stderrText)};
        }
        return {true, {}};
    });
}

void WifiService::clearError() {
    if (!errorMessage_.isEmpty()) {
        errorMessage_.clear();
        emit stateChanged();
    }
}

} // namespace os::shell
