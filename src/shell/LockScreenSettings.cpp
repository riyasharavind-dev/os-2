#include "LockScreenSettings.hpp"
#include "os/common/Config.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSet>
#include <QTextStream>
#include <QVariantMap>

#include <pwd.h>
#include <unistd.h>

namespace os::shell {

LockScreenSettings::LockScreenSettings(QObject* parent)
    : QObject(parent),
      wallpaperUrl_(defaultWallpaperUrl()) {
    load();
}

QString LockScreenSettings::defaultWallpaperUrl() {
    const QString systemWp = QStringLiteral("/usr/share/os/assets/wallpaper.png");
    if (QFileInfo::exists(systemWp)) {
        return QStringLiteral("file://") + systemWp;
    }
    return QStringLiteral("qrc:/assets/wallpaper.png");
}

QString LockScreenSettings::configFilePath() const {
    return QDir::homePath() + QStringLiteral("/.config/os/lockscreen.conf");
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
}

void LockScreenSettings::save() const {
    const QString path = configFilePath();
    QDir().mkpath(QFileInfo(path).absolutePath());

    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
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
}

void LockScreenSettings::setWallpaperUrl(const QString& url) {
    if (wallpaperUrl_ != url && !url.isEmpty()) {
        wallpaperUrl_ = url;
        save();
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
        const QStringList files = dir.entryList(
            {QStringLiteral("*.png"), QStringLiteral("*.jpg"), QStringLiteral("*.jpeg")},
            QDir::Files);
        for (const QString& f : files) {
            if (f == QStringLiteral("logo.png") ||
                f == QStringLiteral("settings.png") ||
                f == QStringLiteral("files.png")) {
                continue;
            }
            addEntry(QFileInfo(f).baseName(), QStringLiteral("file://") + dir.filePath(f));
        }
    }

    return list;
}

} // namespace os::shell
