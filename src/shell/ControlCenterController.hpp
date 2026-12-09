#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

namespace os::shell {

class BatteryMonitor;
class FileIndexService;
class NotificationManager;
class ShellController;

/**
 * @brief Real system-integrated backend for the OS Control Center.
 *
 * Probes actual Linux hardware and services (NetworkManager/nmcli, BlueZ/bluetoothctl,
 * rfkill, sysfs backlight/net/iio, PipeWire/PulseAudio, powerprofilesctl, playerctl,
 * screen capture) and persists user-customized Quick Actions and appearance preferences.
 */
class ControlCenterController : public QObject {
    Q_OBJECT

    // Connectivity
    Q_PROPERTY(bool wifiAvailable READ wifiAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY stateChanged)
    Q_PROPERTY(bool wifiConnected READ wifiConnected NOTIFY stateChanged)
    Q_PROPERTY(QString wifiSsid READ wifiSsid NOTIFY stateChanged)
    Q_PROPERTY(QVariantList wifiNetworks READ wifiNetworks NOTIFY stateChanged)

    Q_PROPERTY(bool bluetoothAvailable READ bluetoothAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY stateChanged)
    Q_PROPERTY(QVariantList bluetoothDevices READ bluetoothDevices NOTIFY stateChanged)

    Q_PROPERTY(bool airplaneMode READ airplaneMode NOTIFY stateChanged)
    Q_PROPERTY(bool hotspotAvailable READ hotspotAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool hotspotActive READ hotspotActive NOTIFY stateChanged)
    Q_PROPERTY(bool vpnAvailable READ vpnAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool vpnActive READ vpnActive NOTIFY stateChanged)
    Q_PROPERTY(QString vpnName READ vpnName NOTIFY stateChanged)
    Q_PROPERTY(bool ethernetConnected READ ethernetConnected NOTIFY stateChanged)
    Q_PROPERTY(QString ethernetInterface READ ethernetInterface NOTIFY stateChanged)
    Q_PROPERTY(bool castAvailable READ castAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool nearbySharingAvailable READ nearbySharingAvailable NOTIFY stateChanged)

    // Display & Appearance
    Q_PROPERTY(bool brightnessAvailable READ brightnessAvailable NOTIFY stateChanged)
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY stateChanged)
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY darkModeChanged)
    Q_PROPERTY(bool nightLightAvailable READ nightLightAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool nightLight READ nightLight WRITE setNightLight NOTIFY stateChanged)
    Q_PROPERTY(bool autoRotateAvailable READ autoRotateAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool autoRotate READ autoRotate WRITE setAutoRotate NOTIFY stateChanged)

    // Sound & Media
    Q_PROPERTY(bool audioAvailable READ audioAvailable NOTIFY stateChanged)
    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY stateChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY stateChanged)
    Q_PROPERTY(bool micAvailable READ micAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool micMuted READ micMuted WRITE setMicMuted NOTIFY stateChanged)
    Q_PROPERTY(QVariantList audioOutputs READ audioOutputs NOTIFY stateChanged)
    Q_PROPERTY(QString activeAudioOutput READ activeAudioOutput NOTIFY stateChanged)
    Q_PROPERTY(QVariantList audioInputs READ audioInputs NOTIFY stateChanged)
    Q_PROPERTY(QString activeAudioInput READ activeAudioInput NOTIFY stateChanged)

    Q_PROPERTY(bool mediaAvailable READ mediaAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool mediaPlaying READ mediaPlaying NOTIFY stateChanged)
    Q_PROPERTY(QString mediaTitle READ mediaTitle NOTIFY stateChanged)
    Q_PROPERTY(QString mediaArtist READ mediaArtist NOTIFY stateChanged)

    // Power & Battery
    Q_PROPERTY(bool powerModeAvailable READ powerModeAvailable NOTIFY stateChanged)
    Q_PROPERTY(QString powerMode READ powerMode WRITE setPowerMode NOTIFY stateChanged)
    Q_PROPERTY(bool batterySaver READ batterySaver WRITE setBatterySaver NOTIFY stateChanged)

    // Privacy & Security
    Q_PROPERTY(bool cameraAvailable READ cameraAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool cameraPrivacy READ cameraPrivacy WRITE setCameraPrivacy NOTIFY stateChanged)
    Q_PROPERTY(bool locationAvailable READ locationAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool doNotDisturb READ doNotDisturb WRITE setDoNotDisturb NOTIFY stateChanged)
    Q_PROPERTY(bool focusMode READ focusMode WRITE setFocusMode NOTIFY stateChanged)

    // System Tools
    Q_PROPERTY(bool recordingAvailable READ recordingAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool recording READ recording NOTIFY stateChanged)

    // Customizable Quick Actions & Feedback
    Q_PROPERTY(QVariantList quickActionsCatalog READ quickActionsCatalog CONSTANT)
    Q_PROPERTY(QStringList activeActionIds READ activeActionIds NOTIFY layoutChanged)
    Q_PROPERTY(QVariantList activeActions READ activeActions NOTIFY layoutChanged)
    Q_PROPERTY(QString lastFeedback READ lastFeedback NOTIFY feedbackChanged)

public:
    ControlCenterController(ShellController* shellController,
                            BatteryMonitor* batteryMonitor,
                            NotificationManager* notificationManager,
                            FileIndexService* fileIndexService,
                            QObject* parent = nullptr);
    ~ControlCenterController() override;

    void setSettingsPathForTesting(const QString& path);
    void setSysfsRootForTesting(const QString& root);
    void setProbeExternalToolsForTesting(bool enabled) { probeExternalTools_ = enabled; }

    // Getters
    bool wifiAvailable() const { return wifiAvailable_; }
    bool wifiEnabled() const { return wifiEnabled_; }
    bool wifiConnected() const { return wifiConnected_; }
    QString wifiSsid() const { return wifiSsid_; }
    QVariantList wifiNetworks() const { return wifiNetworks_; }

    bool bluetoothAvailable() const { return bluetoothAvailable_; }
    bool bluetoothEnabled() const { return bluetoothEnabled_; }
    QVariantList bluetoothDevices() const { return bluetoothDevices_; }

    bool airplaneMode() const { return airplaneMode_; }
    bool hotspotAvailable() const { return hotspotAvailable_; }
    bool hotspotActive() const { return hotspotActive_; }
    bool vpnAvailable() const { return vpnAvailable_; }
    bool vpnActive() const { return vpnActive_; }
    QString vpnName() const { return vpnName_; }
    bool ethernetConnected() const { return ethernetConnected_; }
    QString ethernetInterface() const { return ethernetInterface_; }
    bool castAvailable() const { return castAvailable_; }
    bool nearbySharingAvailable() const { return nearbySharingAvailable_; }

    bool brightnessAvailable() const { return brightnessAvailable_; }
    int brightness() const { return brightness_; }
    bool darkMode() const { return darkMode_; }
    bool nightLightAvailable() const { return nightLightAvailable_; }
    bool nightLight() const { return nightLight_; }
    bool autoRotateAvailable() const { return autoRotateAvailable_; }
    bool autoRotate() const { return autoRotate_; }

    bool audioAvailable() const { return audioAvailable_; }
    int volume() const { return volume_; }
    bool muted() const { return muted_; }
    bool micAvailable() const { return micAvailable_; }
    bool micMuted() const { return micMuted_; }
    QVariantList audioOutputs() const { return audioOutputs_; }
    QString activeAudioOutput() const { return activeAudioOutput_; }
    QVariantList audioInputs() const { return audioInputs_; }
    QString activeAudioInput() const { return activeAudioInput_; }

    bool mediaAvailable() const { return mediaAvailable_; }
    bool mediaPlaying() const { return mediaPlaying_; }
    QString mediaTitle() const { return mediaTitle_; }
    QString mediaArtist() const { return mediaArtist_; }

    bool powerModeAvailable() const { return powerModeAvailable_; }
    QString powerMode() const { return powerMode_; }
    bool batterySaver() const { return powerMode_ == QStringLiteral("power-saver"); }

    bool cameraAvailable() const { return cameraAvailable_; }
    bool cameraPrivacy() const { return cameraPrivacy_; }
    bool locationAvailable() const { return locationAvailable_; }
    bool doNotDisturb() const;
    bool focusMode() const { return focusMode_; }

    bool recordingAvailable() const { return recordingAvailable_; }
    bool recording() const { return recording_; }

    QVariantList quickActionsCatalog() const;
    QStringList activeActionIds() const { return activeActionIds_; }
    QVariantList activeActions() const;
    QString lastFeedback() const { return lastFeedback_; }

    // Actions
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void clearFeedback();

    Q_INVOKABLE void setWifiEnabled(bool enabled);
    Q_INVOKABLE void refreshWifiNetworks();
    Q_INVOKABLE void connectWifi(const QString& ssid, const QString& password = QString());

    Q_INVOKABLE void setBluetoothEnabled(bool enabled);
    Q_INVOKABLE void refreshBluetoothDevices();
    Q_INVOKABLE void connectBluetoothDevice(const QString& mac, bool connect);

    Q_INVOKABLE void setAirplaneMode(bool enabled);
    Q_INVOKABLE void setHotspotActive(bool active);
    Q_INVOKABLE void toggleVpn();
    Q_INVOKABLE void triggerUnsupportedAction(const QString& label, const QString& reason);

    Q_INVOKABLE void setBrightness(int percent);
    Q_INVOKABLE void setDarkMode(bool enabled);
    Q_INVOKABLE void setNightLight(bool enabled);
    Q_INVOKABLE void setAutoRotate(bool enabled);

    Q_INVOKABLE void setVolume(int percent);
    Q_INVOKABLE void setMuted(bool muted);
    Q_INVOKABLE void setMicMuted(bool muted);
    Q_INVOKABLE void selectAudioOutput(const QString& name);
    Q_INVOKABLE void selectAudioInput(const QString& name);

    Q_INVOKABLE void mediaPlayPause();
    Q_INVOKABLE void mediaNext();
    Q_INVOKABLE void mediaPrevious();

    Q_INVOKABLE void setPowerMode(const QString& mode);
    Q_INVOKABLE void setBatterySaver(bool enabled);

    Q_INVOKABLE void setCameraPrivacy(bool enabled);
    Q_INVOKABLE void setDoNotDisturb(bool enabled);
    Q_INVOKABLE void setFocusMode(bool enabled);
    Q_INVOKABLE void lockScreen();

    Q_INVOKABLE QString captureScreenshot();
    Q_INVOKABLE void toggleScreenRecording();

    Q_INVOKABLE void requestOpenSettings(const QString& section);
    Q_INVOKABLE void requestOpenNotifications();

    // Quick Action Layout Customization
    Q_INVOKABLE void addQuickAction(const QString& id);
    Q_INVOKABLE void removeQuickAction(const QString& id);
    Q_INVOKABLE void moveQuickAction(int fromIndex, int toIndex);
    Q_INVOKABLE void resetQuickActions();

signals:
    void stateChanged();
    void darkModeChanged();
    void layoutChanged();
    void feedbackChanged();
    void openSettingsRequested(const QString& section);
    void openNotificationsRequested();

private:
    struct CommandResult {
        bool started = false;
        int exitCode = -1;
        QString stdoutText;
        QString stderrText;
    };

    CommandResult runCommand(const QString& program,
                             const QStringList& args,
                             int timeoutMs = 4000) const;
    static bool hasExecutable(const QString& name);
    void setFeedback(const QString& message);
    void loadPreferences();
    void savePreferences() const;
    void probeConnectivity();
    void probeDisplayAndSensors();
    void probeAudioAndMedia();
    void probePowerAndPrivacy();

    ShellController* shellController_ = nullptr;
    BatteryMonitor* batteryMonitor_ = nullptr;
    NotificationManager* notificationManager_ = nullptr;
    FileIndexService* fileIndexService_ = nullptr;

    QString settingsPath_;
    QString sysfsRoot_ = QStringLiteral("/sys");
    bool probeExternalTools_ = true;
    QTimer pollTimer_;
    QProcess* recordingProcess_ = nullptr;
    QString currentRecordingPath_;

    bool wifiAvailable_ = false;
    bool wifiEnabled_ = false;
    bool wifiConnected_ = false;
    QString wifiSsid_;
    QVariantList wifiNetworks_;

    bool bluetoothAvailable_ = false;
    bool bluetoothEnabled_ = false;
    QVariantList bluetoothDevices_;

    bool airplaneMode_ = false;
    bool hotspotAvailable_ = false;
    bool hotspotActive_ = false;
    bool vpnAvailable_ = false;
    bool vpnActive_ = false;
    QString vpnName_;
    bool ethernetConnected_ = false;
    QString ethernetInterface_;
    bool castAvailable_ = false;
    bool nearbySharingAvailable_ = false;

    bool brightnessAvailable_ = false;
    QString backlightDevicePath_;
    int brightnessMax_ = 100;
    int brightness_ = 100;
    bool darkMode_ = false;
    bool nightLightAvailable_ = false;
    bool nightLight_ = false;
    bool autoRotateAvailable_ = false;
    bool autoRotate_ = false;

    bool audioAvailable_ = false;
    int volume_ = 50;
    bool muted_ = false;
    bool micAvailable_ = false;
    bool micMuted_ = false;
    QVariantList audioOutputs_;
    QString activeAudioOutput_;
    QVariantList audioInputs_;
    QString activeAudioInput_;

    bool mediaAvailable_ = false;
    bool mediaPlaying_ = false;
    QString mediaTitle_;
    QString mediaArtist_;

    bool powerModeAvailable_ = false;
    QString powerMode_ = QStringLiteral("balanced");

    bool cameraAvailable_ = false;
    bool cameraPrivacy_ = false;
    bool locationAvailable_ = false;
    bool focusMode_ = false;

    bool recordingAvailable_ = false;
    bool recording_ = false;

    QStringList activeActionIds_;
    QString lastFeedback_;
};

} // namespace os::shell
