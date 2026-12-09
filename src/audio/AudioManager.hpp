#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

namespace os::audio {

/**
 * @brief Centralized OS-wide audio service managing ALSA hardware detection,
 *        PipeWire/WirePlumber/pipewire-pulse session health, master volume,
 *        output/input device routing, and per-application audio streams.
 */
class AudioManager : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool hardwareDetected READ hardwareDetected NOTIFY stateChanged)
    Q_PROPERTY(QStringList alsaCards READ alsaCards NOTIFY stateChanged)
    Q_PROPERTY(bool serverAvailable READ serverAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool pipewireActive READ pipewireActive NOTIFY stateChanged)
    Q_PROPERTY(bool wireplumberActive READ wireplumberActive NOTIFY stateChanged)
    Q_PROPERTY(bool pulseCompatActive READ pulseCompatActive NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY stateChanged)

    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY stateChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY stateChanged)
    Q_PROPERTY(bool micAvailable READ micAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool micMuted READ micMuted WRITE setMicMuted NOTIFY stateChanged)

    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY stateChanged)
    Q_PROPERTY(QString defaultOutput READ defaultOutput NOTIFY stateChanged)
    Q_PROPERTY(QString defaultOutputDescription READ defaultOutputDescription NOTIFY stateChanged)
    Q_PROPERTY(QVariantList inputs READ inputs NOTIFY stateChanged)
    Q_PROPERTY(QString defaultInput READ defaultInput NOTIFY stateChanged)
    Q_PROPERTY(QVariantList streams READ streams NOTIFY stateChanged)

    Q_PROPERTY(bool mediaAvailable READ mediaAvailable NOTIFY mediaChanged)
    Q_PROPERTY(bool mediaPlaying READ mediaPlaying NOTIFY mediaChanged)
    Q_PROPERTY(QString mediaTitle READ mediaTitle NOTIFY mediaChanged)
    Q_PROPERTY(QString mediaApp READ mediaApp NOTIFY mediaChanged)
    Q_PROPERTY(bool mediaCanSkip READ mediaCanSkip NOTIFY mediaChanged)

public:
    explicit AudioManager(QObject* parent = nullptr);
    ~AudioManager() override;

    void setAsoundCardsPathForTesting(const QString& path);
    void setProbeExternalToolsForTesting(bool enabled) { probeExternalTools_ = enabled; }

    bool hardwareDetected() const { return hardwareDetected_; }
    QStringList alsaCards() const { return alsaCards_; }
    bool serverAvailable() const { return serverAvailable_; }
    bool pipewireActive() const { return pipewireActive_; }
    bool wireplumberActive() const { return wireplumberActive_; }
    bool pulseCompatActive() const { return pulseCompatActive_; }
    QString statusText() const { return statusText_; }
    QString errorMessage() const { return errorMessage_; }

    int volume() const { return volume_; }
    bool muted() const { return muted_; }
    bool micAvailable() const { return micAvailable_; }
    bool micMuted() const { return micMuted_; }

    QVariantList outputs() const { return outputs_; }
    QString defaultOutput() const { return defaultOutput_; }
    QString defaultOutputDescription() const { return defaultOutputDescription_; }
    QVariantList inputs() const { return inputs_; }
    QString defaultInput() const { return defaultInput_; }
    QVariantList streams() const { return streams_; }

    bool mediaAvailable() const { return mediaAvailable_; }
    bool mediaPlaying() const { return mediaPlaying_; }
    QString mediaTitle() const { return mediaTitle_; }
    QString mediaApp() const { return mediaApp_; }
    bool mediaCanSkip() const { return mediaCanSkip_; }

    Q_INVOKABLE void initializeAsync();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void restartAudioServices();

    Q_INVOKABLE void setVolume(int percent);
    Q_INVOKABLE void adjustVolume(int delta);
    Q_INVOKABLE void setMuted(bool muted);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void setMicMuted(bool muted);
    Q_INVOKABLE void selectOutput(const QString& sinkName);
    Q_INVOKABLE void selectInput(const QString& sourceName);

    Q_INVOKABLE void setStreamVolume(int streamId, int percent);
    Q_INVOKABLE void setStreamMuted(int streamId, bool muted);
    Q_INVOKABLE bool playTestSound();

    Q_INVOKABLE void setBrowserMediaSession(bool active, bool playing, const QString& title);
    Q_INVOKABLE void clearBrowserMediaSession();
    Q_INVOKABLE void mediaPlayPause();
    Q_INVOKABLE void mediaNext();
    Q_INVOKABLE void mediaPrevious();

signals:
    void stateChanged();
    void mediaChanged();
    void browserMediaPlayPauseRequested();

private:
    struct CmdResult {
        int exitCode = -1;
        QString stdoutText;
        QString stderrText;
    };

    CmdResult runCmd(const QString& program, const QStringList& args, int timeoutMs = 2500) const;
    static bool hasExe(const QString& name);
    void probeAlsaHardware();
    void probeServiceHealth();
    void probePipeWireControls();
    void probeStreams();
    void probeMediaSession();
    void updateStatusSummary();

    QString asoundCardsPath_ = QStringLiteral("/proc/asound/cards");
    bool probeExternalTools_ = true;
    QTimer pollTimer_;

    bool hardwareDetected_ = false;
    QStringList alsaCards_;
    bool serverAvailable_ = false;
    bool pipewireActive_ = false;
    bool wireplumberActive_ = false;
    bool pulseCompatActive_ = false;
    QString statusText_;
    QString errorMessage_;

    int volume_ = 50;
    bool muted_ = false;
    bool micAvailable_ = false;
    bool micMuted_ = false;

    QVariantList outputs_;
    QString defaultOutput_;
    QString defaultOutputDescription_;
    QVariantList inputs_;
    QString defaultInput_;
    QVariantList streams_;

    bool mediaAvailable_ = false;
    bool mediaPlaying_ = false;
    QString mediaTitle_;
    QString mediaApp_;
    bool mediaCanSkip_ = false;
    bool mprisActive_ = false;

    bool browserMediaActive_ = false;
    bool browserMediaPlaying_ = false;
    QString browserMediaTitle_;
};

} // namespace os::audio
