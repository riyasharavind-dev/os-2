#include "DepthEffectService.hpp"
#include "LockScreenSettings.hpp"

#include <QCoreApplication>
#include <QFile>
#include <QString>
#include <QTemporaryDir>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::shell::DepthEffectService;
using os::shell::LockScreenSettings;

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    QTemporaryDir tmpDir;
    CHECK(tmpDir.isValid());

    // Depth Effect reports the missing semantic segmentation backend honestly.
    {
        DepthEffectService depth;
        depth.processWallpaper(QStringLiteral("file:///wallpaper.png"), true);
        CHECK(!depth.supported());
        CHECK(!depth.processing());
        CHECK(depth.foregroundUrl().isEmpty());
        CHECK(depth.statusText().contains(QStringLiteral("Unavailable")));
    }

    // LockScreenSettings persistence + snapshot apply/cancel
    {
        const QString cfgPath = tmpDir.filePath(QStringLiteral("lockscreen.conf"));
        LockScreenSettings ls;
        ls.setConfigPathForTesting(cfgPath);

        ls.beginEditingSnapshot();
        ls.setWallpaperUrl(QStringLiteral("file:///tmp/preview.png"));
        ls.setDepthEffectEnabled(true);
        ls.setClockStyle(QStringLiteral("classic"));
        ls.setClockPosition(QStringLiteral("top"));
        ls.setClockFontFamily(QStringLiteral("serif"));
        ls.setClockSize(QStringLiteral("large"));
        ls.setClockTimeFormat(QStringLiteral("24-hour"));
        ls.setClockDateFormat(QStringLiteral("day-month"));
        ls.setShowControlCenterIcon(false);
        ls.setAllowControlCenterWhenLocked(true);
        ls.setShowChargingIndicator(false);
        ls.setChargingPosition(QStringLiteral("bottom-center"));
        ls.setNotificationLayout(QStringLiteral("compact"));
        ls.setHideSensitive(false);

        CHECK(!QFile::exists(cfgPath));
        // Cancel restores previous snapshot
        ls.cancelEditingSnapshot();
        CHECK(ls.wallpaperUrl() != QStringLiteral("file:///tmp/preview.png"));
        CHECK(!ls.depthEffectEnabled());
        CHECK(ls.clockStyle() == QStringLiteral("editorial"));
        CHECK(ls.clockPosition() == QStringLiteral("left"));
        CHECK(ls.clockFontFamily() == QStringLiteral("sans-serif"));
        CHECK(ls.clockSize() == QStringLiteral("medium"));
        CHECK(ls.clockTimeFormat() == QStringLiteral("12-hour"));
        CHECK(ls.clockDateFormat() == QStringLiteral("month-day"));
        CHECK(ls.showControlCenterIcon());
        CHECK(!ls.allowControlCenterWhenLocked());
        CHECK(ls.showChargingIndicator());

        // Apply persists across reload
        ls.beginEditingSnapshot();
        ls.setWallpaperUrl(QStringLiteral("file:///tmp/applied.png"));
        ls.setDepthEffectEnabled(true);
        ls.setShowControlCenterIcon(false);
        ls.setAllowControlCenterWhenLocked(true);
        ls.setShowChargingIndicator(false);
        ls.setChargingPosition(QStringLiteral("bottom-center"));
        ls.setClockStyle(QStringLiteral("classic"));
        ls.setClockFontFamily(QStringLiteral("monospace"));
        ls.setClockSize(QStringLiteral("small"));
        ls.setClockTimeFormat(QStringLiteral("24-hour"));
        ls.setClockDateFormat(QStringLiteral("long"));
        ls.setNotificationLayout(QStringLiteral("compact"));
        ls.setShowPreviews(false);
        ls.setHideSensitive(true);
        ls.applyChanges();

        LockScreenSettings reloaded;
        reloaded.setConfigPathForTesting(cfgPath);
        CHECK(reloaded.wallpaperUrl() == QStringLiteral("file:///tmp/applied.png"));
        CHECK(reloaded.depthEffectEnabled());
        CHECK(!reloaded.showControlCenterIcon());
        CHECK(reloaded.allowControlCenterWhenLocked());
        CHECK(!reloaded.showChargingIndicator());
        CHECK(reloaded.chargingPosition() == QStringLiteral("bottom-center"));
        CHECK(reloaded.clockStyle() == QStringLiteral("classic"));
        CHECK(reloaded.clockFontFamily() == QStringLiteral("monospace"));
        CHECK(reloaded.clockSize() == QStringLiteral("small"));
        CHECK(reloaded.clockTimeFormat() == QStringLiteral("24-hour"));
        CHECK(reloaded.clockDateFormat() == QStringLiteral("long"));
        CHECK(reloaded.notificationLayout() == QStringLiteral("compact"));
        CHECK(!reloaded.showPreviews());
        CHECK(reloaded.hideSensitive());
        CHECK(!reloaded.depthSupported());
        CHECK(reloaded.depthStatusText().contains(QStringLiteral("Unavailable")));
    }

    std::cout << "test_lockscreen_settings: all assertions passed\n";
    return 0;
}
