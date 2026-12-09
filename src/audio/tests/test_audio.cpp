#include "AudioManager.hpp"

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

using os::audio::AudioManager;

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());
    const QString cardsPath = QDir(tempDir.path()).filePath(QStringLiteral("cards"));

    // 1. No audio hardware detected
    AudioManager audio;
    audio.setProbeExternalToolsForTesting(false);
    audio.setAsoundCardsPathForTesting(cardsPath);
    CHECK(!audio.hardwareDetected());
    CHECK(audio.alsaCards().isEmpty());
    CHECK(!audio.serverAvailable());
    CHECK(audio.statusText().contains(QStringLiteral("No ALSA audio hardware")));

    // Unavailable actions report clear error without crashing
    audio.setVolume(80);
    CHECK(!audio.errorMessage().isEmpty());
    CHECK(!audio.playTestSound());

    // 2. VirtualBox ICH AC97 / HDA card detection in /proc/asound/cards
    {
        QFile f(cardsPath);
        CHECK(f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate));
        QTextStream out(&f);
        out << " 0 [I82801AAICH    ]: ICH - Intel 82801AA-ICH\n";
        out << "                      Intel 82801AA-ICH with STAC9700,83,84 at irq 21\n";
    }
    audio.refresh();
    CHECK(audio.hardwareDetected());
    CHECK(audio.alsaCards().size() == 1);
    CHECK(audio.alsaCards().first().contains(QStringLiteral("Intel 82801AA-ICH")));

    // 3. Browser media session detection & stale state cleanup
    CHECK(!audio.mediaAvailable());
    audio.setBrowserMediaSession(true, true, QStringLiteral("YouTube — Test Video"));
    CHECK(audio.mediaAvailable());
    CHECK(audio.mediaPlaying());
    CHECK(audio.mediaTitle() == QStringLiteral("YouTube — Test Video"));
    CHECK(audio.mediaApp() == QStringLiteral("Browser"));
    CHECK(!audio.mediaCanSkip());

    bool playPauseSignalEmitted = false;
    QObject::connect(&audio, &AudioManager::browserMediaPlayPauseRequested,
                     [&playPauseSignalEmitted]() { playPauseSignalEmitted = true; });
    audio.mediaPlayPause();
    CHECK(playPauseSignalEmitted);
    CHECK(!audio.mediaPlaying());

    audio.clearBrowserMediaSession();
    CHECK(!audio.mediaAvailable());
    CHECK(audio.mediaTitle().isEmpty());

    std::cout << "test_audio: all assertions passed\n";
    return 0;
}
