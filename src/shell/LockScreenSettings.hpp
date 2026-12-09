#pragma once

#include "DepthEffectService.hpp"

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

namespace os::shell {

/**
 * @brief Persistent Lock Screen configuration (independent of Desktop wallpaper).
 */
class LockScreenSettings : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString wallpaperUrl READ wallpaperUrl WRITE setWallpaperUrl NOTIFY settingsChanged)
    Q_PROPERTY(bool showClock READ showClock WRITE setShowClock NOTIFY settingsChanged)
    Q_PROPERTY(bool showDate READ showDate WRITE setShowDate NOTIFY settingsChanged)
    Q_PROPERTY(bool showWeekday READ showWeekday WRITE setShowWeekday NOTIFY settingsChanged)
    Q_PROPERTY(bool showSeconds READ showSeconds WRITE setShowSeconds NOTIFY settingsChanged)
    Q_PROPERTY(bool showIsland READ showIsland WRITE setShowIsland NOTIFY settingsChanged)
    Q_PROPERTY(bool notificationsEnabled READ notificationsEnabled WRITE setNotificationsEnabled NOTIFY settingsChanged)
    Q_PROPERTY(bool showPreviews READ showPreviews WRITE setShowPreviews NOTIFY settingsChanged)
    Q_PROPERTY(bool hideSensitive READ hideSensitive WRITE setHideSensitive NOTIFY settingsChanged)
    Q_PROPERTY(bool showUnreadBadge READ showUnreadBadge WRITE setShowUnreadBadge NOTIFY settingsChanged)
    Q_PROPERTY(bool showPowerControls READ showPowerControls WRITE setShowPowerControls NOTIFY settingsChanged)
    Q_PROPERTY(bool depthEffectEnabled READ depthEffectEnabled WRITE setDepthEffectEnabled NOTIFY settingsChanged)
    Q_PROPERTY(bool depthProcessing READ depthProcessing NOTIFY depthStateChanged)
    Q_PROPERTY(bool depthSupported READ depthSupported NOTIFY depthStateChanged)
    Q_PROPERTY(QString depthForegroundUrl READ depthForegroundUrl NOTIFY depthStateChanged)
    Q_PROPERTY(QString depthStatusText READ depthStatusText NOTIFY depthStateChanged)
    Q_PROPERTY(QString clockStyle READ clockStyle WRITE setClockStyle NOTIFY settingsChanged)
    Q_PROPERTY(QString clockPosition READ clockPosition WRITE setClockPosition NOTIFY settingsChanged)
    Q_PROPERTY(QString clockFontFamily READ clockFontFamily WRITE setClockFontFamily NOTIFY settingsChanged)
    Q_PROPERTY(QString clockSize READ clockSize WRITE setClockSize NOTIFY settingsChanged)
    Q_PROPERTY(QString clockTimeFormat READ clockTimeFormat WRITE setClockTimeFormat NOTIFY settingsChanged)
    Q_PROPERTY(QString clockDateFormat READ clockDateFormat WRITE setClockDateFormat NOTIFY settingsChanged)
    Q_PROPERTY(bool showControlCenterIcon READ showControlCenterIcon WRITE setShowControlCenterIcon NOTIFY settingsChanged)
    Q_PROPERTY(bool allowControlCenterWhenLocked READ allowControlCenterWhenLocked WRITE setAllowControlCenterWhenLocked NOTIFY settingsChanged)
    Q_PROPERTY(bool showChargingIndicator READ showChargingIndicator WRITE setShowChargingIndicator NOTIFY settingsChanged)
    Q_PROPERTY(QString chargingPosition READ chargingPosition WRITE setChargingPosition NOTIFY settingsChanged)
    Q_PROPERTY(QString notificationLayout READ notificationLayout WRITE setNotificationLayout NOTIFY settingsChanged)

public:
    explicit LockScreenSettings(QObject* parent = nullptr);

    void setConfigPathForTesting(const QString& path);

    QString wallpaperUrl() const { return wallpaperUrl_; }
    bool showClock() const { return showClock_; }
    bool showDate() const { return showDate_; }
    bool showWeekday() const { return showWeekday_; }
    bool showSeconds() const { return showSeconds_; }
    bool showIsland() const { return showIsland_; }
    bool notificationsEnabled() const { return notificationsEnabled_; }
    bool showPreviews() const { return showPreviews_; }
    bool hideSensitive() const { return hideSensitive_; }
    bool showUnreadBadge() const { return showUnreadBadge_; }
    bool showPowerControls() const { return showPowerControls_; }
    bool depthEffectEnabled() const { return depthEffectEnabled_; }
    bool depthProcessing() const { return depthService_.processing(); }
    bool depthSupported() const { return depthService_.supported(); }
    QString depthForegroundUrl() const { return depthService_.foregroundUrl(); }
    QString depthStatusText() const { return depthService_.statusText(); }
    QString clockStyle() const { return clockStyle_; }
    QString clockPosition() const { return clockPosition_; }
    QString clockFontFamily() const { return clockFontFamily_; }
    QString clockSize() const { return clockSize_; }
    QString clockTimeFormat() const { return clockTimeFormat_; }
    QString clockDateFormat() const { return clockDateFormat_; }
    bool showControlCenterIcon() const { return showControlCenterIcon_; }
    bool allowControlCenterWhenLocked() const { return allowControlCenterWhenLocked_; }
    bool showChargingIndicator() const { return showChargingIndicator_; }
    QString chargingPosition() const { return chargingPosition_; }
    QString notificationLayout() const { return notificationLayout_; }

    void setWallpaperUrl(const QString& url);
    void setShowClock(bool v);
    void setShowDate(bool v);
    void setShowWeekday(bool v);
    void setShowSeconds(bool v);
    void setShowIsland(bool v);
    void setNotificationsEnabled(bool v);
    void setShowPreviews(bool v);
    void setHideSensitive(bool v);
    void setShowUnreadBadge(bool v);
    void setShowPowerControls(bool v);
    void setDepthEffectEnabled(bool v);
    void setClockStyle(const QString& style);
    void setClockPosition(const QString& pos);
    void setClockFontFamily(const QString& family);
    void setClockSize(const QString& size);
    void setClockTimeFormat(const QString& format);
    void setClockDateFormat(const QString& format);
    void setShowControlCenterIcon(bool v);
    void setAllowControlCenterWhenLocked(bool v);
    void setShowChargingIndicator(bool v);
    void setChargingPosition(const QString& pos);
    void setNotificationLayout(const QString& layout);

    Q_INVOKABLE void beginEditingSnapshot();
    Q_INVOKABLE void applyChanges();
    Q_INVOKABLE void cancelEditingSnapshot();
    Q_INVOKABLE void restoreDefaultWallpaper();
    Q_INVOKABLE QVariantList availableWallpapers() const;

signals:
    void settingsChanged();
    void depthStateChanged();

private:
    void load();
    void save() const;
    static QString defaultWallpaperUrl();
    QString configFilePath() const;

    QString wallpaperUrl_;
    bool showClock_ = true;
    bool showDate_ = true;
    bool showWeekday_ = true;
    bool showSeconds_ = false;
    bool showIsland_ = true;
    bool notificationsEnabled_ = true;
    bool showPreviews_ = true;
    bool hideSensitive_ = true;
    bool showUnreadBadge_ = true;
    bool showPowerControls_ = true;
    bool depthEffectEnabled_ = false;
    QString clockStyle_ = QStringLiteral("editorial");
    QString clockPosition_ = QStringLiteral("left");
    QString clockFontFamily_ = QStringLiteral("sans-serif");
    QString clockSize_ = QStringLiteral("medium");
    QString clockTimeFormat_ = QStringLiteral("12-hour");
    QString clockDateFormat_ = QStringLiteral("month-day");
    bool showControlCenterIcon_ = true;
    bool allowControlCenterWhenLocked_ = false;
    bool showChargingIndicator_ = true;
    QString chargingPosition_ = QStringLiteral("top-right");
    QString notificationLayout_ = QStringLiteral("card");

    QString configPathOverride_;
    QVariantMap editSnapshot_;
    bool editingSnapshot_ = false;
    DepthEffectService depthService_;
};

} // namespace os::shell
