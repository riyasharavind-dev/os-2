#pragma once

#include <QByteArray>
#include <QFutureWatcher>
#include <QObject>
#include <QString>
#include <QVariantList>

#include <functional>

namespace os::shell {

struct WifiScanSnapshot {
    bool serviceAvailable = false;
    bool hardwareAvailable = false;
    bool enabled = false;
    bool connected = false;
    QString connectedSsid;
    int connectedSignal = 0;
    QString connectedSecurity;
    QString interfaceName;
    QString driverName;
    QString ipAddress;
    QString macAddress;
    QVariantList networks;
    QVariantList savedNetworks;
    QString errorMessage;
};

struct WifiDeviceInfo {
    bool available = false;
    QString interfaceName;
    QString state;
};

struct WifiOpResult {
    bool ok = false;
    QString message;
};

/**
 * @brief Centralized, asynchronous Wi-Fi backend backed by NetworkManager (nmcli).
 *
 * Shared as a single source of truth between Control Center and Settings.
 * Never blocks the UI thread and never stores or logs Wi-Fi passwords.
 */
class WifiService : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool serviceAvailable READ serviceAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool hardwareAvailable READ hardwareAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool enabled READ enabled NOTIFY stateChanged)
    Q_PROPERTY(bool connected READ connected NOTIFY stateChanged)
    Q_PROPERTY(QString connectedSsid READ connectedSsid NOTIFY stateChanged)
    Q_PROPERTY(int connectedSignal READ connectedSignal NOTIFY stateChanged)
    Q_PROPERTY(QString connectedSecurity READ connectedSecurity NOTIFY stateChanged)
    Q_PROPERTY(QString interfaceName READ interfaceName NOTIFY stateChanged)
    Q_PROPERTY(QString driverName READ driverName NOTIFY stateChanged)
    Q_PROPERTY(QString ipAddress READ ipAddress NOTIFY stateChanged)
    Q_PROPERTY(QString macAddress READ macAddress NOTIFY stateChanged)
    Q_PROPERTY(bool scanning READ scanning NOTIFY stateChanged)
    Q_PROPERTY(bool connecting READ connecting NOTIFY stateChanged)
    Q_PROPERTY(QString connectingSsid READ connectingSsid NOTIFY stateChanged)
    Q_PROPERTY(QVariantList networks READ networks NOTIFY stateChanged)
    Q_PROPERTY(QVariantList savedNetworks READ savedNetworks NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY stateChanged)

public:
    using ScanProbeForTesting = std::function<WifiScanSnapshot(bool)>;
    using OperationHandlerForTesting = std::function<WifiOpResult(const QString&, const QString&)>;

    explicit WifiService(QObject* parent = nullptr);
    ~WifiService() override;

    void setProbeExternalToolsForTesting(bool enabled) { probeExternalTools_ = enabled; }
    void setScanProbeForTesting(ScanProbeForTesting probe) { scanProbeForTesting_ = probe; }
    void setOperationHandlerForTesting(OperationHandlerForTesting handler) { operationHandlerForTesting_ = handler; }
    void applySnapshotForTesting(const WifiScanSnapshot& snap);
    void setActivityForTesting(bool scanning, bool connecting, const QString& ssid = QString());

    bool serviceAvailable() const { return snapshot_.serviceAvailable; }
    bool hardwareAvailable() const { return snapshot_.hardwareAvailable; }
    bool enabled() const { return snapshot_.enabled; }
    bool connected() const { return snapshot_.connected; }
    QString connectedSsid() const { return snapshot_.connectedSsid; }
    int connectedSignal() const { return snapshot_.connectedSignal; }
    QString connectedSecurity() const { return snapshot_.connectedSecurity; }
    QString interfaceName() const { return snapshot_.interfaceName; }
    QString driverName() const { return snapshot_.driverName; }
    QString ipAddress() const { return snapshot_.ipAddress; }
    QString macAddress() const { return snapshot_.macAddress; }
    bool scanning() const { return scanning_; }
    bool connecting() const { return connecting_; }
    QString connectingSsid() const { return connectingSsid_; }
    QVariantList networks() const { return snapshot_.networks; }
    QVariantList savedNetworks() const { return snapshot_.savedNetworks; }
    QString statusText() const;
    QString errorMessage() const { return errorMessage_; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void scanNetworks();
    Q_INVOKABLE void setWifiEnabled(bool enabled);
    Q_INVOKABLE void connectToNetwork(const QString& ssid, QString password = QString());
    Q_INVOKABLE void disconnectCurrent();
    Q_INVOKABLE void forgetNetwork(const QString& name);
    Q_INVOKABLE void clearError();

    // Pure parsers for deterministic unit testing
    static QStringList splitNmcliEscapedLine(const QString& line);
    static WifiDeviceInfo parseWifiDeviceStatusOutput(const QString& output);
    static WifiDeviceInfo selectWifiDevice(const QString& nmcliOutput,
                                           const QStringList& sysfsWirelessInterfaces);
    static QVariantList parseWifiScanOutput(const QString& output, const QSet<QString>& savedNames);
    static void applyWifiScanResults(WifiScanSnapshot& snapshot,
                                     const QString& output,
                                     const QSet<QString>& savedNames);
    static QVariantList parseSavedConnectionsOutput(const QString& output);
    static bool isValidSsid(const QString& ssid);
    static QStringList wifiConnectArguments(const QString& ssid, const QString& profileName, bool secured);
    static QStringList wifiActivateArguments(const QString& profileName, bool secured);
    static QByteArray wifiPasswordInput(const QString& password);
    static QString diagnoseNmcliFailure(const QString& message);

signals:
    void stateChanged();
    void connectionSucceeded(const QString& ssid);
    void connectionFailed(const QString& message);

private:
    static WifiScanSnapshot probeSystemState(bool triggerRescan);
    void requestProbe(bool triggerRescan);
    void startOperation(const QString& operation, const QString& target, std::function<WifiOpResult()> worker);

    WifiScanSnapshot snapshot_;
    bool scanning_ = false;
    bool connecting_ = false;
    QString connectingSsid_;
    QString errorMessage_;
    bool probeExternalTools_ = true;
    bool scanInFlight_ = false;
    bool operationInFlight_ = false;
    bool probePending_ = false;
    bool pendingRescan_ = false;
    quint64 stateGeneration_ = 0;
    quint64 scanGeneration_ = 0;
    ScanProbeForTesting scanProbeForTesting_;
    OperationHandlerForTesting operationHandlerForTesting_;

    QFutureWatcher<WifiScanSnapshot> scanWatcher_;
    QFutureWatcher<WifiOpResult> opWatcher_;
};

} // namespace os::shell
