#include "AudioManager.hpp"
#include "os/common/Logger.hpp"

#include <QFile>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QVariantMap>

#include <algorithm>

namespace os::audio {

AudioManager::AudioManager(QObject* parent)
    : QObject(parent) {
    pollTimer_.setInterval(3000);
    connect(&pollTimer_, &QTimer::timeout, this, &AudioManager::refresh);
}

AudioManager::~AudioManager() {
    pollTimer_.stop();
}

void AudioManager::setAsoundCardsPathForTesting(const QString& path) {
    pollTimer_.stop();
    asoundCardsPath_ = path;
    refresh();
}

bool AudioManager::hasExe(const QString& name) {
    return !QStandardPaths::findExecutable(name).isEmpty();
}

AudioManager::CmdResult AudioManager::runCmd(const QString& program,
                                             const QStringList& args,
                                             int timeoutMs) const {
    CmdResult res;
    if (!probeExternalTools_) {
        return res;
    }
    const QString exe = QStandardPaths::findExecutable(program);
    if (exe.isEmpty()) {
        return res;
    }
    QProcess proc;
    proc.start(exe, args);
    if (!proc.waitForStarted(1200)) {
        return res;
    }
    if (!proc.waitForFinished(timeoutMs)) {
        proc.kill();
        proc.waitForFinished(400);
        res.stderrText = QStringLiteral("Timed out");
        return res;
    }
    res.exitCode = proc.exitCode();
    res.stdoutText = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
    res.stderrText = QString::fromUtf8(proc.readAllStandardError()).trimmed();
    return res;
}

void AudioManager::initializeAsync() {
    QTimer::singleShot(150, this, [this]() {
        if (probeExternalTools_ && hasExe(QStringLiteral("systemctl"))) {
            QProcess::startDetached(
                QStandardPaths::findExecutable(QStringLiteral("systemctl")),
                {QStringLiteral("--user"), QStringLiteral("start"),
                 QStringLiteral("pipewire.socket"),
                 QStringLiteral("pipewire-pulse.socket"),
                 QStringLiteral("wireplumber.service")});
        }
        refresh();
        if (!pollTimer_.isActive()) {
            pollTimer_.start();
        }
    });
}

void AudioManager::restartAudioServices() {
    if (!probeExternalTools_ || !hasExe(QStringLiteral("systemctl"))) {
        errorMessage_ = QStringLiteral("systemctl unavailable to restart PipeWire services.");
        emit stateChanged();
        return;
    }
    const auto res = runCmd(QStringLiteral("systemctl"),
                            {QStringLiteral("--user"), QStringLiteral("restart"),
                             QStringLiteral("pipewire.service"),
                             QStringLiteral("pipewire-pulse.service"),
                             QStringLiteral("wireplumber.service")},
                            5000);
    if (res.exitCode != 0) {
        errorMessage_ = QStringLiteral("Failed to restart audio services: %1").arg(res.stderrText);
    } else {
        errorMessage_.clear();
    }
    refresh();
}

void AudioManager::refresh() {
    probeAlsaHardware();
    probeServiceHealth();
    probePipeWireControls();
    probeStreams();
    probeMediaSession();
    updateStatusSummary();
    emit stateChanged();
}

void AudioManager::probeAlsaHardware() {
    alsaCards_.clear();
    hardwareDetected_ = false;

    QFile f(asoundCardsPath_);
    if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString content = QString::fromUtf8(f.readAll());
        for (const QString& line : content.split('\n', Qt::SkipEmptyParts)) {
            const QString trimmed = line.trimmed();
            if (!trimmed.isEmpty() && trimmed.at(0).isDigit() && trimmed.contains('[')) {
                alsaCards_.append(trimmed);
            }
        }
        hardwareDetected_ = !alsaCards_.isEmpty();
    }
}

void AudioManager::probeServiceHealth() {
    pipewireActive_ = false;
    wireplumberActive_ = false;
    pulseCompatActive_ = false;
    serverAvailable_ = false;

    if (!probeExternalTools_) {
        return;
    }

    if (hasExe(QStringLiteral("systemctl"))) {
        pipewireActive_ = (runCmd(QStringLiteral("systemctl"),
                                  {QStringLiteral("--user"), QStringLiteral("is-active"), QStringLiteral("pipewire")}).exitCode == 0);
        wireplumberActive_ = (runCmd(QStringLiteral("systemctl"),
                                     {QStringLiteral("--user"), QStringLiteral("is-active"), QStringLiteral("wireplumber")}).exitCode == 0);
        pulseCompatActive_ = (runCmd(QStringLiteral("systemctl"),
                                     {QStringLiteral("--user"), QStringLiteral("is-active"), QStringLiteral("pipewire-pulse")}).exitCode == 0);
    }

    if (hasExe(QStringLiteral("pactl"))) {
        const auto info = runCmd(QStringLiteral("pactl"), {QStringLiteral("info")});
        if (info.exitCode == 0) {
            serverAvailable_ = true;
            if (info.stdoutText.contains(QStringLiteral("PipeWire"), Qt::CaseInsensitive)) {
                pipewireActive_ = true;
                pulseCompatActive_ = true;
            }
        }
    } else if (hasExe(QStringLiteral("wpctl"))) {
        const auto st = runCmd(QStringLiteral("wpctl"), {QStringLiteral("status")});
        if (st.exitCode == 0) {
            serverAvailable_ = true;
            pipewireActive_ = true;
            wireplumberActive_ = true;
        }
    }
}

void AudioManager::probePipeWireControls() {
    outputs_.clear();
    inputs_.clear();
    defaultOutput_.clear();
    defaultOutputDescription_.clear();
    defaultInput_.clear();
    micAvailable_ = false;

    if (!serverAvailable_) {
        return;
    }

    if (hasExe(QStringLiteral("pactl"))) {
        const auto volRes = runCmd(QStringLiteral("pactl"),
                                   {QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")});
        if (volRes.exitCode == 0) {
            static const QRegularExpression pctRe(QStringLiteral("(\\d+)%"));
            const auto m = pctRe.match(volRes.stdoutText);
            if (m.hasMatch()) {
                volume_ = std::clamp(m.captured(1).toInt(), 0, 100);
            }
        }

        const auto muteRes = runCmd(QStringLiteral("pactl"),
                                    {QStringLiteral("get-sink-mute"), QStringLiteral("@DEFAULT_SINK@")});
        if (muteRes.exitCode == 0) {
            muted_ = muteRes.stdoutText.contains(QStringLiteral("yes"), Qt::CaseInsensitive);
        }

        const auto srcMute = runCmd(QStringLiteral("pactl"),
                                    {QStringLiteral("get-source-mute"), QStringLiteral("@DEFAULT_SOURCE@")});
        if (srcMute.exitCode == 0) {
            micAvailable_ = true;
            micMuted_ = srcMute.stdoutText.contains(QStringLiteral("yes"), Qt::CaseInsensitive);
        }

        const auto defSink = runCmd(QStringLiteral("pactl"), {QStringLiteral("get-default-sink")});
        if (defSink.exitCode == 0) {
            defaultOutput_ = defSink.stdoutText;
        }

        const auto sinks = runCmd(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("sinks")});
        if (sinks.exitCode == 0) {
            QString curName;
            QString curDesc;
            auto flushSink = [&]() {
                if (curName.isEmpty()) return;
                QVariantMap m;
                m.insert(QStringLiteral("name"), curName);
                m.insert(QStringLiteral("description"), curDesc.isEmpty() ? curName : curDesc);
                m.insert(QStringLiteral("active"), curName == defaultOutput_);
                outputs_.append(m);
                if (curName == defaultOutput_) {
                    defaultOutputDescription_ = curDesc.isEmpty() ? curName : curDesc;
                }
                curName.clear();
                curDesc.clear();
            };
            for (const QString& raw : sinks.stdoutText.split('\n')) {
                const QString line = raw.trimmed();
                if (line.startsWith(QStringLiteral("Sink #"))) {
                    flushSink();
                } else if (line.startsWith(QStringLiteral("Name:"))) {
                    curName = line.mid(5).trimmed();
                } else if (line.startsWith(QStringLiteral("Description:"))) {
                    curDesc = line.mid(12).trimmed();
                }
            }
            flushSink();
        }

        const auto defSrc = runCmd(QStringLiteral("pactl"), {QStringLiteral("get-default-source")});
        if (defSrc.exitCode == 0) {
            defaultInput_ = defSrc.stdoutText;
        }
        const auto srcs = runCmd(QStringLiteral("pactl"),
                                 {QStringLiteral("list"), QStringLiteral("short"), QStringLiteral("sources")});
        if (srcs.exitCode == 0) {
            for (const QString& line : srcs.stdoutText.split('\n', Qt::SkipEmptyParts)) {
                const QStringList cols = line.split('\t');
                if (cols.size() >= 2 && !cols[1].endsWith(QStringLiteral(".monitor"))) {
                    QVariantMap m;
                    m.insert(QStringLiteral("name"), cols[1]);
                    m.insert(QStringLiteral("active"), cols[1] == defaultInput_);
                    inputs_.append(m);
                }
            }
        }
    }
}

void AudioManager::probeStreams() {
    streams_.clear();
    if (!serverAvailable_ || !hasExe(QStringLiteral("pactl"))) {
        return;
    }

    const auto res = runCmd(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("sink-inputs")});
    if (res.exitCode != 0) {
        return;
    }

    int curId = -1;
    QString curApp;
    QString curMedia;
    int curVol = 100;
    bool curMuted = false;
    static const QRegularExpression pctRe(QStringLiteral("(\\d+)%"));

    auto flushStream = [&]() {
        if (curId < 0) return;
        QVariantMap s;
        s.insert(QStringLiteral("id"), curId);
        s.insert(QStringLiteral("appName"), curApp.isEmpty() ? (curMedia.isEmpty() ? QStringLiteral("Application") : curMedia) : curApp);
        s.insert(QStringLiteral("mediaName"), curMedia);
        s.insert(QStringLiteral("volume"), curVol);
        s.insert(QStringLiteral("muted"), curMuted);
        streams_.append(s);
        curId = -1;
        curApp.clear();
        curMedia.clear();
        curVol = 100;
        curMuted = false;
    };

    for (const QString& raw : res.stdoutText.split('\n')) {
        const QString line = raw.trimmed();
        if (line.startsWith(QStringLiteral("Sink Input #"))) {
            flushStream();
            curId = line.mid(12).toInt();
        } else if (line.startsWith(QStringLiteral("Mute:"))) {
            curMuted = line.contains(QStringLiteral("yes"), Qt::CaseInsensitive);
        } else if (line.startsWith(QStringLiteral("Volume:"))) {
            const auto m = pctRe.match(line);
            if (m.hasMatch()) {
                curVol = std::clamp(m.captured(1).toInt(), 0, 150);
            }
        } else if (line.startsWith(QStringLiteral("application.name ="))) {
            curApp = line.section('=', 1).trimmed().remove('"');
        } else if (line.startsWith(QStringLiteral("media.name ="))) {
            curMedia = line.section('=', 1).trimmed().remove('"');
        }
    }
    flushStream();
}

void AudioManager::updateStatusSummary() {
    if (!hardwareDetected_) {
        statusText_ = QStringLiteral("No ALSA audio hardware detected");
        return;
    }
    if (!serverAvailable_) {
        statusText_ = QStringLiteral("Audio server offline (PipeWire/Pulse unavailable)");
        return;
    }
    statusText_ = defaultOutputDescription_.isEmpty()
        ? QStringLiteral("PipeWire Audio Ready")
        : defaultOutputDescription_;
}

void AudioManager::setVolume(int percent) {
    const int clamped = std::clamp(percent, 0, 100);
    if (!serverAvailable_) {
        errorMessage_ = QStringLiteral("Audio server unavailable.");
        emit stateChanged();
        return;
    }
    if (hasExe(QStringLiteral("pactl"))) {
        runCmd(QStringLiteral("pactl"),
               {QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"),
                QStringLiteral("%1%").arg(clamped)});
    } else if (hasExe(QStringLiteral("wpctl"))) {
        runCmd(QStringLiteral("wpctl"),
               {QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                QString::number(clamped / 100.0, 'f', 2)});
    }
    volume_ = clamped;
    errorMessage_.clear();
    emit stateChanged();
}

void AudioManager::adjustVolume(int delta) {
    setVolume(volume_ + delta);
}

void AudioManager::setMuted(bool muted) {
    if (!serverAvailable_) {
        errorMessage_ = QStringLiteral("Audio server unavailable.");
        emit stateChanged();
        return;
    }
    if (hasExe(QStringLiteral("pactl"))) {
        runCmd(QStringLiteral("pactl"),
               {QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"),
                muted ? QStringLiteral("1") : QStringLiteral("0")});
    }
    muted_ = muted;
    errorMessage_.clear();
    emit stateChanged();
}

void AudioManager::toggleMute() {
    setMuted(!muted_);
}

void AudioManager::setMicMuted(bool muted) {
    if (!serverAvailable_ || !micAvailable_) {
        errorMessage_ = QStringLiteral("Microphone input unavailable.");
        emit stateChanged();
        return;
    }
    runCmd(QStringLiteral("pactl"),
           {QStringLiteral("set-source-mute"), QStringLiteral("@DEFAULT_SOURCE@"),
            muted ? QStringLiteral("1") : QStringLiteral("0")});
    micMuted_ = muted;
    errorMessage_.clear();
    emit stateChanged();
}

void AudioManager::selectOutput(const QString& sinkName) {
    if (!serverAvailable_ || sinkName.trimmed().isEmpty()) return;
    runCmd(QStringLiteral("pactl"), {QStringLiteral("set-default-sink"), sinkName.trimmed()});
    refresh();
}

void AudioManager::selectInput(const QString& sourceName) {
    if (!serverAvailable_ || sourceName.trimmed().isEmpty()) return;
    runCmd(QStringLiteral("pactl"), {QStringLiteral("set-default-source"), sourceName.trimmed()});
    refresh();
}

void AudioManager::setStreamVolume(int streamId, int percent) {
    if (!serverAvailable_ || streamId < 0) return;
    const int clamped = std::clamp(percent, 0, 100);
    runCmd(QStringLiteral("pactl"),
           {QStringLiteral("set-sink-input-volume"), QString::number(streamId),
            QStringLiteral("%1%").arg(clamped)});
    probeStreams();
    emit stateChanged();
}

void AudioManager::setStreamMuted(int streamId, bool muted) {
    if (!serverAvailable_ || streamId < 0) return;
    runCmd(QStringLiteral("pactl"),
           {QStringLiteral("set-sink-input-mute"), QString::number(streamId),
            muted ? QStringLiteral("1") : QStringLiteral("0")});
    probeStreams();
    emit stateChanged();
}

bool AudioManager::playTestSound() {
    if (!hardwareDetected_ || !serverAvailable_) {
        errorMessage_ = hardwareDetected_
            ? QStringLiteral("Audio server unavailable for test playback.")
            : QStringLiteral("No ALSA audio hardware detected (check VirtualBox Audio settings).");
        emit stateChanged();
        return false;
    }
    const QStringList candidates = {
        QStringLiteral("/usr/share/sounds/freedesktop/stereo/bell.oga"),
        QStringLiteral("/usr/share/sounds/alsa/Front_Center.wav")
    };
    for (const QString& s : candidates) {
        if (QFile::exists(s)) {
            if (hasExe(QStringLiteral("paplay"))) {
                return QProcess::startDetached(QStandardPaths::findExecutable(QStringLiteral("paplay")), {s});
            }
            if (hasExe(QStringLiteral("pw-play"))) {
                return QProcess::startDetached(QStandardPaths::findExecutable(QStringLiteral("pw-play")), {s});
            }
        }
    }
    if (hasExe(QStringLiteral("speaker-test"))) {
        return QProcess::startDetached(QStandardPaths::findExecutable(QStringLiteral("speaker-test")),
                                       {QStringLiteral("-t"), QStringLiteral("sine"), QStringLiteral("-f"), QStringLiteral("440"), QStringLiteral("-l"), QStringLiteral("1")});
    }
    errorMessage_ = QStringLiteral("No audio test utility (paplay/pw-play/speaker-test) installed.");
    emit stateChanged();
    return false;
}

void AudioManager::probeMediaSession() {
    bool nextAvail = false;
    bool nextPlaying = false;
    QString nextTitle;
    QString nextApp;
    bool nextCanSkip = false;
    bool nextMpris = false;

    if (probeExternalTools_ && hasExe(QStringLiteral("playerctl"))) {
        const auto st = runCmd(QStringLiteral("playerctl"), {QStringLiteral("status")});
        if (st.exitCode == 0 && !st.stdoutText.isEmpty() &&
            st.stdoutText != QStringLiteral("Stopped")) {
            nextAvail = true;
            nextMpris = true;
            nextCanSkip = true;
            nextPlaying = (st.stdoutText == QStringLiteral("Playing"));
            nextTitle = runCmd(QStringLiteral("playerctl"),
                               {QStringLiteral("metadata"), QStringLiteral("title")}).stdoutText;
            nextApp = runCmd(QStringLiteral("playerctl"),
                             {QStringLiteral("metadata"), QStringLiteral("playerName")}).stdoutText;
            if (nextApp.isEmpty()) {
                nextApp = QStringLiteral("Media Player");
            }
        }
    }

    if (!nextAvail && browserMediaActive_) {
        nextAvail = true;
        nextPlaying = browserMediaPlaying_;
        nextTitle = browserMediaTitle_.isEmpty() ? QStringLiteral("Browser Media") : browserMediaTitle_;
        nextApp = QStringLiteral("Browser");
        nextCanSkip = false;
    }

    if (mediaAvailable_ != nextAvail || mediaPlaying_ != nextPlaying ||
        mediaTitle_ != nextTitle || mediaApp_ != nextApp ||
        mediaCanSkip_ != nextCanSkip || mprisActive_ != nextMpris) {
        mediaAvailable_ = nextAvail;
        mediaPlaying_ = nextPlaying;
        mediaTitle_ = nextTitle;
        mediaApp_ = nextApp;
        mediaCanSkip_ = nextCanSkip;
        mprisActive_ = nextMpris;
        emit mediaChanged();
    }
}

void AudioManager::setBrowserMediaSession(bool active, bool playing, const QString& title) {
    browserMediaActive_ = active;
    browserMediaPlaying_ = active && playing;
    browserMediaTitle_ = active ? title.trimmed() : QString();
    probeMediaSession();
}

void AudioManager::clearBrowserMediaSession() {
    setBrowserMediaSession(false, false, QString());
}

void AudioManager::mediaPlayPause() {
    if (!mediaAvailable_) {
        return;
    }
    if (mprisActive_ && hasExe(QStringLiteral("playerctl"))) {
        runCmd(QStringLiteral("playerctl"), {QStringLiteral("play-pause")});
        probeMediaSession();
        return;
    }
    if (browserMediaActive_) {
        browserMediaPlaying_ = !browserMediaPlaying_;
        emit browserMediaPlayPauseRequested();
        probeMediaSession();
    }
}

void AudioManager::mediaNext() {
    if (mprisActive_ && hasExe(QStringLiteral("playerctl"))) {
        runCmd(QStringLiteral("playerctl"), {QStringLiteral("next")});
        probeMediaSession();
    }
}

void AudioManager::mediaPrevious() {
    if (mprisActive_ && hasExe(QStringLiteral("playerctl"))) {
        runCmd(QStringLiteral("playerctl"), {QStringLiteral("previous")});
        probeMediaSession();
    }
}

} // namespace os::audio
