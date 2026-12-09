#include "LockScreenSettings.hpp"
#include "os/common/Config.hpp"

#include <QDir>
#include <QFileInfo>
#include <QFile>
#include <QImageReader>
#include <QSaveFile>
#include <QSet>
#include <QTextStream>
#include <QUrl>
#include <QVariantMap>
#include <QDebug>

#include <pwd.h>
#include <unistd.h>

namespace os::shell {

LockScreenSettings::LockScreenSettings(QObject* parent)
    : QObject(parent),
      wallpaperUrl_(defaultWallpaperUrl()) {
    connect(&depthService_, &DepthEffectService::stateChanged,
            this, &LockScreenSettings::depthStateChanged);
    load();
    if (depthEffectEnabled_) {
        depthService_.processWallpaper(wallpaperUrl_, true);
    }
}

void LockScreenSettings::setConfigPathForTesting(const QString& path) {
    configPathOverride_ = path;
    load();
    if (depthEffectEnabled_) {
        depthService_.processWallpaper(wallpaperUrl_, true);
    }
}

QString LockScreenSettings::defaultWallpaperUrl() {
    const QString systemWp = QStringLiteral("/usr/share/os/assets/wallpaper.png");
    if (QFileInfo::exists(systemWp)) {
        return QStringLiteral("file://") + systemWp;
    }
    return QStringLiteral("qrc:/assets/wallpaper.png");
}

QString LockScreenSettings::configFilePath() const {
    return configPathOverride_.isEmpty()
        ? (QDir::homePath() + QStringLiteral("/.config/os/lockscreen.conf"))
        : configPathOverride_;
}

void LockScreenSettings::load() {
    common::Config cfg;
    QString resolvedConf = configFilePath();
    if (!QFileInfo::exists(resolvedConf) && geteuid() == 0) {
        QFile lastUserFile(QStringLiteral("/etc/os/last-user"));
        if (lastUserFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
            const QString lastUser = QString::fromUtf8(lastUserFile.readAll()).trimmed();
            if (!lastUser.isEmpty()) {
                if (struct passwd* pw = getpwnam(lastUser.toUtf8().constData())) {
                    const QString lastUserConf = QString::fromUtf8(pw->pw_dir) +
                                                 QStringLiteral("/.config/os/lockscreen.conf");
                    if (QFileInfo::exists(lastUserConf)) {
                        resolvedConf = lastUserConf;
                    }
                }
            }
        }
    }

    if (QFileInfo::exists(resolvedConf)) {
        cfg.loadFromFile(resolvedConf.toStdString());
    } else if (QFileInfo::exists(QStringLiteral("/etc/os/lockscreen.conf"))) {
        cfg.loadFromFile("/etc/os/lockscreen.conf");
    } else {
        return;
    }

    const std::string wp = cfg.getString("wallpaper_url", wallpaperUrl_.toStdString());
    if (!wp.empty()) {
        wallpaperUrl_ = QString::fromStdString(wp);
    }
    showClock_ = cfg.getBool("show_clock", showClock_);
    showDate_ = cfg.getBool("show_date", showDate_);
    showWeekday_ = cfg.getBool("show_weekday", showWeekday_);
    showSeconds_ = cfg.getBool("show_seconds", showSeconds_);
    showIsland_ = cfg.getBool("show_island", showIsland_);
    notificationsEnabled_ = cfg.getBool("notifications_enabled", notificationsEnabled_);
    showPreviews_ = cfg.getBool("show_previews", showPreviews_);
    hideSensitive_ = cfg.getBool("hide_sensitive", hideSensitive_);
    showUnreadBadge_ = cfg.getBool("show_unread_badge", showUnreadBadge_);
    showPowerControls_ = cfg.getBool("show_power_controls", showPowerControls_);
    depthEffectEnabled_ = cfg.getBool("depth_effect_enabled", depthEffectEnabled_);
    clockStyle_ = QString::fromStdString(cfg.getString("clock_style", clockStyle_.toStdString()));
    clockPosition_ = QString::fromStdString(cfg.getString("clock_position", clockPosition_.toStdString()));
    const QString fontFamily = QString::fromStdString(
        cfg.getString("clock_font_family", clockFontFamily_.toStdString()));
    clockFontFamily_ = fontFamily == QStringLiteral("serif") ||
                               fontFamily == QStringLiteral("monospace")
                           ? fontFamily
                           : QStringLiteral("sans-serif");
    const QString clockSize = QString::fromStdString(
        cfg.getString("clock_size", clockSize_.toStdString()));
    clockSize_ = clockSize == QStringLiteral("small") || clockSize == QStringLiteral("large")
                     ? clockSize
                     : QStringLiteral("medium");
    const QString timeFormat = QString::fromStdString(
        cfg.getString("clock_time_format", clockTimeFormat_.toStdString()));
    clockTimeFormat_ = timeFormat == QStringLiteral("24-hour")
                           ? QStringLiteral("24-hour")
                           : QStringLiteral("12-hour");
    const QString dateFormat = QString::fromStdString(
        cfg.getString("clock_date_format", clockDateFormat_.toStdString()));
    clockDateFormat_ = dateFormat == QStringLiteral("day-month") ||
                               dateFormat == QStringLiteral("long")
                           ? dateFormat
                           : QStringLiteral("month-day");
    showControlCenterIcon_ = cfg.getBool("show_control_center_icon", showControlCenterIcon_);
    allowControlCenterWhenLocked_ = cfg.getBool("allow_control_center_when_locked", allowControlCenterWhenLocked_);
    showChargingIndicator_ = cfg.getBool("show_charging_indicator", showChargingIndicator_);
    chargingPosition_ = QString::fromStdString(cfg.getString("charging_position", chargingPosition_.toStdString()));
    notificationLayout_ = QString::fromStdString(cfg.getString("notification_layout", notificationLayout_.toStdString()));
}

void LockScreenSettings::save() const {
    if (editingSnapshot_) {
        return;
    }

    const QString path = configFilePath();
    QDir().mkpath(QFileInfo(path).absolutePath());

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        qWarning() << "Unable to write Lock Screen settings:" << path << file.errorString();
        return;
    }
    QTextStream out(&file);
    out << "wallpaper_url=" << wallpaperUrl_ << "\n";
    out << "show_clock=" << (showClock_ ? "true" : "false") << "\n";
    out << "show_date=" << (showDate_ ? "true" : "false") << "\n";
    out << "show_weekday=" << (showWeekday_ ? "true" : "false") << "\n";
    out << "show_seconds=" << (showSeconds_ ? "true" : "false") << "\n";
    out << "show_island=" << (showIsland_ ? "true" : "false") << "\n";
    out << "notifications_enabled=" << (notificationsEnabled_ ? "true" : "false") << "\n";
    out << "show_previews=" << (showPreviews_ ? "true" : "false") << "\n";
    out << "hide_sensitive=" << (hideSensitive_ ? "true" : "false") << "\n";
    out << "show_unread_badge=" << (showUnreadBadge_ ? "true" : "false") << "\n";
    out << "show_power_controls=" << (showPowerControls_ ? "true" : "false") << "\n";
    out << "depth_effect_enabled=" << (depthEffectEnabled_ ? "true" : "false") << "\n";
    out << "clock_style=" << clockStyle_ << "\n";
    out << "clock_position=" << clockPosition_ << "\n";
    out << "clock_font_family=" << clockFontFamily_ << "\n";
    out << "clock_size=" << clockSize_ << "\n";
    out << "clock_time_format=" << clockTimeFormat_ << "\n";
    out << "clock_date_format=" << clockDateFormat_ << "\n";
    out << "show_control_center_icon=" << (showControlCenterIcon_ ? "true" : "false") << "\n";
    out << "allow_control_center_when_locked=" << (allowControlCenterWhenLocked_ ? "true" : "false") << "\n";
    out << "show_charging_indicator=" << (showChargingIndicator_ ? "true" : "false") << "\n";
    out << "charging_position=" << chargingPosition_ << "\n";
    out << "notification_layout=" << notificationLayout_ << "\n";
    out.flush();
    if (out.status() != QTextStream::Ok || !file.commit()) {
        qWarning() << "Unable to commit Lock Screen settings:" << path << file.errorString();
    }
}

void LockScreenSettings::setWallpaperUrl(const QString& url) {
    if (wallpaperUrl_ != url && !url.isEmpty()) {
        wallpaperUrl_ = url;
        save();
        if (depthEffectEnabled_) {
            depthService_.processWallpaper(wallpaperUrl_, true);
        }
        emit settingsChanged();
    }
}

void LockScreenSettings::setShowClock(bool v) {
    if (showClock_ != v) { showClock_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowDate(bool v) {
    if (showDate_ != v) { showDate_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowWeekday(bool v) {
    if (showWeekday_ != v) { showWeekday_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowSeconds(bool v) {
    if (showSeconds_ != v) { showSeconds_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowIsland(bool v) {
    if (showIsland_ != v) { showIsland_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setNotificationsEnabled(bool v) {
    if (notificationsEnabled_ != v) { notificationsEnabled_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowPreviews(bool v) {
    if (showPreviews_ != v) { showPreviews_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setHideSensitive(bool v) {
    if (hideSensitive_ != v) { hideSensitive_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowUnreadBadge(bool v) {
    if (showUnreadBadge_ != v) { showUnreadBadge_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowPowerControls(bool v) {
    if (showPowerControls_ != v) { showPowerControls_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setDepthEffectEnabled(bool v) {
    if (depthEffectEnabled_ != v) {
        depthEffectEnabled_ = v;
        save();
        depthService_.processWallpaper(wallpaperUrl_, depthEffectEnabled_);
        emit settingsChanged();
    }
}
void LockScreenSettings::setClockStyle(const QString& style) {
    const QString norm = (style == QStringLiteral("classic")) ? QStringLiteral("classic") : QStringLiteral("editorial");
    if (clockStyle_ != norm) { clockStyle_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setClockPosition(const QString& pos) {
    const QString norm = (pos == QStringLiteral("top")) ? QStringLiteral("top") : QStringLiteral("left");
    if (clockPosition_ != norm) { clockPosition_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setClockFontFamily(const QString& family) {
    const QString norm = family == QStringLiteral("serif") || family == QStringLiteral("monospace")
                             ? family
                             : QStringLiteral("sans-serif");
    if (clockFontFamily_ != norm) { clockFontFamily_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setClockSize(const QString& size) {
    const QString norm = size == QStringLiteral("small") || size == QStringLiteral("large")
                             ? size
                             : QStringLiteral("medium");
    if (clockSize_ != norm) { clockSize_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setClockTimeFormat(const QString& format) {
    const QString norm = format == QStringLiteral("24-hour")
                             ? QStringLiteral("24-hour")
                             : QStringLiteral("12-hour");
    if (clockTimeFormat_ != norm) { clockTimeFormat_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setClockDateFormat(const QString& format) {
    const QString norm = format == QStringLiteral("day-month") || format == QStringLiteral("long")
                             ? format
                             : QStringLiteral("month-day");
    if (clockDateFormat_ != norm) { clockDateFormat_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowControlCenterIcon(bool v) {
    if (showControlCenterIcon_ != v) { showControlCenterIcon_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setAllowControlCenterWhenLocked(bool v) {
    if (allowControlCenterWhenLocked_ != v) { allowControlCenterWhenLocked_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setShowChargingIndicator(bool v) {
    if (showChargingIndicator_ != v) { showChargingIndicator_ = v; save(); emit settingsChanged(); }
}
void LockScreenSettings::setChargingPosition(const QString& pos) {
    const QString norm = (pos == QStringLiteral("bottom-center")) ? QStringLiteral("bottom-center") : QStringLiteral("top-right");
    if (chargingPosition_ != norm) { chargingPosition_ = norm; save(); emit settingsChanged(); }
}
void LockScreenSettings::setNotificationLayout(const QString& layout) {
    const QString norm = (layout == QStringLiteral("compact")) ? QStringLiteral("compact") : QStringLiteral("card");
    if (notificationLayout_ != norm) { notificationLayout_ = norm; save(); emit settingsChanged(); }
}

void LockScreenSettings::beginEditingSnapshot() {
    editingSnapshot_ = true;
    editSnapshot_ = QVariantMap{
        {QStringLiteral("wallpaperUrl"), wallpaperUrl_},
        {QStringLiteral("showClock"), showClock_},
        {QStringLiteral("showDate"), showDate_},
        {QStringLiteral("showWeekday"), showWeekday_},
        {QStringLiteral("showSeconds"), showSeconds_},
        {QStringLiteral("showIsland"), showIsland_},
        {QStringLiteral("notificationsEnabled"), notificationsEnabled_},
        {QStringLiteral("showPreviews"), showPreviews_},
        {QStringLiteral("hideSensitive"), hideSensitive_},
        {QStringLiteral("showUnreadBadge"), showUnreadBadge_},
        {QStringLiteral("showPowerControls"), showPowerControls_},
        {QStringLiteral("depthEffectEnabled"), depthEffectEnabled_},
        {QStringLiteral("clockStyle"), clockStyle_},
        {QStringLiteral("clockPosition"), clockPosition_},
        {QStringLiteral("clockFontFamily"), clockFontFamily_},
        {QStringLiteral("clockSize"), clockSize_},
        {QStringLiteral("clockTimeFormat"), clockTimeFormat_},
        {QStringLiteral("clockDateFormat"), clockDateFormat_},
        {QStringLiteral("showControlCenterIcon"), showControlCenterIcon_},
        {QStringLiteral("allowControlCenterWhenLocked"), allowControlCenterWhenLocked_},
        {QStringLiteral("showChargingIndicator"), showChargingIndicator_},
        {QStringLiteral("chargingPosition"), chargingPosition_},
        {QStringLiteral("notificationLayout"), notificationLayout_}
    };
}

void LockScreenSettings::applyChanges() {
    editingSnapshot_ = false;
    save();
    beginEditingSnapshot();
    emit settingsChanged();
}

void LockScreenSettings::cancelEditingSnapshot() {
    if (editSnapshot_.isEmpty()) {
        return;
    }
    wallpaperUrl_ = editSnapshot_.value(QStringLiteral("wallpaperUrl")).toString();
    showClock_ = editSnapshot_.value(QStringLiteral("showClock")).toBool();
    showDate_ = editSnapshot_.value(QStringLiteral("showDate")).toBool();
    showWeekday_ = editSnapshot_.value(QStringLiteral("showWeekday")).toBool();
    showSeconds_ = editSnapshot_.value(QStringLiteral("showSeconds")).toBool();
    showIsland_ = editSnapshot_.value(QStringLiteral("showIsland")).toBool();
    notificationsEnabled_ = editSnapshot_.value(QStringLiteral("notificationsEnabled")).toBool();
    showPreviews_ = editSnapshot_.value(QStringLiteral("showPreviews")).toBool();
    hideSensitive_ = editSnapshot_.value(QStringLiteral("hideSensitive")).toBool();
    showUnreadBadge_ = editSnapshot_.value(QStringLiteral("showUnreadBadge")).toBool();
    showPowerControls_ = editSnapshot_.value(QStringLiteral("showPowerControls")).toBool();
    depthEffectEnabled_ = editSnapshot_.value(QStringLiteral("depthEffectEnabled")).toBool();
    clockStyle_ = editSnapshot_.value(QStringLiteral("clockStyle")).toString();
    clockPosition_ = editSnapshot_.value(QStringLiteral("clockPosition")).toString();
    clockFontFamily_ = editSnapshot_.value(QStringLiteral("clockFontFamily")).toString();
    clockSize_ = editSnapshot_.value(QStringLiteral("clockSize")).toString();
    clockTimeFormat_ = editSnapshot_.value(QStringLiteral("clockTimeFormat")).toString();
    clockDateFormat_ = editSnapshot_.value(QStringLiteral("clockDateFormat")).toString();
    showControlCenterIcon_ = editSnapshot_.value(QStringLiteral("showControlCenterIcon")).toBool();
    allowControlCenterWhenLocked_ = editSnapshot_.value(QStringLiteral("allowControlCenterWhenLocked")).toBool();
    showChargingIndicator_ = editSnapshot_.value(QStringLiteral("showChargingIndicator")).toBool();
    chargingPosition_ = editSnapshot_.value(QStringLiteral("chargingPosition")).toString();
    notificationLayout_ = editSnapshot_.value(QStringLiteral("notificationLayout")).toString();
    editingSnapshot_ = false;
    save();
    depthService_.processWallpaper(wallpaperUrl_, depthEffectEnabled_);
    emit settingsChanged();
}

void LockScreenSettings::restoreDefaultWallpaper() {
    setWallpaperUrl(defaultWallpaperUrl());
}

QVariantList LockScreenSettings::availableWallpapers() const {
    QVariantList list;
    QSet<QString> seen;

    auto addEntry = [&](const QString& name, const QString& url) {
        if (!seen.contains(url)) {
            seen.insert(url);
            QVariantMap m;
            m.insert(QStringLiteral("name"), name);
            m.insert(QStringLiteral("url"), url);
            list.append(m);
        }
    };

    addEntry(QStringLiteral("Default OS Wallpaper"), defaultWallpaperUrl());

    QStringList imageFilters;
    for (const QByteArray& format : QImageReader::supportedImageFormats()) {
        imageFilters.append(QStringLiteral("*.") + QString::fromLatin1(format).toLower());
    }
    imageFilters.removeDuplicates();

    const QStringList searchDirs = {
        QStringLiteral("/usr/share/os/assets"),
        QStringLiteral("/usr/share/backgrounds"),
        QDir::homePath() + QStringLiteral("/Pictures")
    };
    for (const QString& dirPath : searchDirs) {
        QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        const QStringList files = dir.entryList(imageFilters, QDir::Files | QDir::Readable);
        for (const QString& fileName : files) {
            const QString filePath = dir.filePath(fileName);
            if (fileName == QStringLiteral("logo.png") ||
                fileName == QStringLiteral("settings.png") ||
                fileName == QStringLiteral("files.png")) {
                continue;
            }
            addEntry(QFileInfo(filePath).baseName(), QUrl::fromLocalFile(filePath).toString());
        }
    }

    return list;
}

} // namespace os::shell
