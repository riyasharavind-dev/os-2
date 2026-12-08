#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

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

public:
    explicit LockScreenSettings(QObject* parent = nullptr);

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

    Q_INVOKABLE void restoreDefaultWallpaper();
    Q_INVOKABLE QVariantList availableWallpapers() const;

signals:
    void settingsChanged();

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
};

} // namespace os::shell
