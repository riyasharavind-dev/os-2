#include "ShellController.hpp"
#include "AuthIpc.hpp"
#include "os/common/Logger.hpp"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QSet>
#include <QTextStream>
#include <QVariantMap>
#include <algorithm>
#include <ctime>

namespace os::shell {

ShellController::ShellController(ShellConfig shellConfig,
                                 os::wallpaper::WallpaperManager wallpaperManager,
                                 QObject* parent)
    : QObject(parent),
      shellConfig_(std::move(shellConfig)),
      wallpaperManager_(std::move(wallpaperManager)),
      stage_(shellConfig_.initialStage),
      activeUsername_(shellConfig_.initialUsername) {
    if (shellConfig_.authFd < 0 && stage_ != "desktop") {
        sessionManager_ = std::make_unique<os::session::SessionManager>(
            shellConfig_.pamService.toStdString());
    }

    updateSystemClock();
    clockTimer_.setInterval(1000);
    connect(&clockTimer_, &QTimer::timeout, this, &ShellController::updateSystemClock);
    clockTimer_.start();

    if (stage_ == "desktop") {
        loadDesktopApps();
    }
}

ShellController::~ShellController() {
    if (sessionManager_) {
        sessionManager_->endSession();
    }
}

QString ShellController::wallpaperUrl() const {
    std::string url = wallpaperManager_.wallpaperUrl();
    if (!url.empty()) {
        return QString::fromStdString(url);
    }
    return QStringLiteral("qrc:/assets/wallpaper.png");
}

QString ShellController::wallpaperBackgroundColor() const {
    return QString::fromStdString(wallpaperManager_.settings().backgroundColor);
}

void ShellController::finishBoot() {
    if (stage_ == "boot") {
        common::Logger::info("ShellController", "Boot complete; transitioning to login screen");
        setStage("login");
    }
}

void ShellController::attemptLogin(const QString& username, const QString& password) {
    if (authenticating_) {
        return;
    }

    const QString trimmedUser = username.trimmed();
    if (trimmedUser.isEmpty()) {
        setAuthError("Please enter your username.");
        return;
    }
    if (password.isEmpty()) {
        setAuthError("Please enter your password.");
        return;
    }

    setAuthError(QString());
    setAuthenticating(true);

    // Supervised greeter mode: delegate PAM + session opening to root supervisor over authFd
    if (shellConfig_.authFd >= 0) {
        std::string userStr = trimmedUser.toStdString();
        std::string passStr = password.toStdString();
        bool sent = ipc::sendString(shellConfig_.authFd, userStr) &&
                    ipc::sendString(shellConfig_.authFd, passStr);
        ipc::wipeString(passStr);

        std::string reply;
        bool gotReply = sent && ipc::recvString(shellConfig_.authFd, reply);
        setAuthenticating(false);

        if (!gotReply) {
            setAuthError("Authentication service unavailable.");
            return;
        }
        if (reply != "OK") {
            const std::string prefix = "ERR:";
            std::string errText = reply.rfind(prefix, 0) == 0
                                      ? reply.substr(prefix.size())
                                      : "Authentication failed.";
            setAuthError(QString::fromStdString(errText));
            return;
        }

        common::Logger::info("ShellController",
                             "Authentication accepted; exiting greeter for non-root desktop handoff");
        QCoreApplication::quit();
        return;
    }

    // Standalone fallback mode
    std::string errorMsg;
    const bool ok = sessionManager_ && sessionManager_->beginSession(
        trimmedUser.toStdString(),
        password.toStdString(),
        &errorMsg);

    setAuthenticating(false);

    if (!ok) {
        setAuthError(QString::fromStdString(
            errorMsg.empty() ? "Authentication failed." : errorMsg));
        return;
    }

    activeUsername_ = trimmedUser;
    emit activeUsernameChanged();
    loadDesktopApps();
    common::Logger::info("ShellController", "Login succeeded; transitioning to desktop");
    setStage("desktop");
}

void ShellController::clearAuthError() {
    setAuthError(QString());
}

void ShellController::logout() {
    if (shellConfig_.initialStage == "desktop") {
        QCoreApplication::quit();
        return;
    }
    if (sessionManager_) {
        sessionManager_->endSession();
    }
    if (!activeUsername_.isEmpty()) {
        activeUsername_.clear();
        emit activeUsernameChanged();
    }
    setAuthError(QString());
    common::Logger::info("ShellController", "Logged out; returning to login screen");
    setStage("login");
}

void ShellController::setStage(const QString& nextStage) {
    if (stage_ != nextStage) {
        stage_ = nextStage;
        emit stageChanged();
    }
}

void ShellController::setAuthError(const QString& message) {
    if (authError_ != message) {
        authError_ = message;
        emit authErrorChanged();
    }
}

void ShellController::setAuthenticating(bool busy) {
    if (authenticating_ != busy) {
        authenticating_ = busy;
        emit authenticatingChanged();
    }
}

void ShellController::updateSystemClock() {
    tzset();
    const QDateTime now = QDateTime::currentDateTime();
    const QString formatted = QLocale::c().toString(now, QStringLiteral("ddd MMM d  h:mm AP"));
    if (dateTimeText_ != formatted) {
        dateTimeText_ = formatted;
        emit dateTimeTextChanged();
    }
}

namespace {

QString resolveAppIconUrl(const QString& iconName) {
    if (iconName.isEmpty()) {
        return {};
    }
    if (iconName.startsWith('/')) {
        return QFileInfo::exists(iconName) ? (QStringLiteral("file://") + iconName) : QString();
    }

    const QStringList searchDirs = {
        QStringLiteral("/usr/share/pixmaps"),
        QStringLiteral("/usr/share/icons/hicolor/48x48/apps"),
        QStringLiteral("/usr/share/icons/hicolor/64x64/apps"),
        QStringLiteral("/usr/share/icons/hicolor/128x128/apps"),
        QStringLiteral("/usr/share/icons/hicolor/256x256/apps")
    };
    const QStringList exts = {QStringLiteral(".png"), QStringLiteral(".jpg"), QString()};

    for (const QString& dir : searchDirs) {
        for (const QString& ext : exts) {
            const QString candidate = dir + QLatin1Char('/') + iconName + ext;
            if (QFileInfo::exists(candidate)) {
                return QStringLiteral("file://") + candidate;
            }
        }
    }
    return {};
}

} // namespace

void ShellController::loadDesktopApps() {
    QStringList appDirs = {
        QStringLiteral("/usr/share/applications"),
        QStringLiteral("/usr/local/share/applications")
    };
    const QString home = QDir::homePath();
    if (!home.isEmpty()) {
        appDirs.append(home + QStringLiteral("/.local/share/applications"));
    }

    QSet<QString> seenNames;
    QList<QVariantMap> entries;

    for (const QString& dirPath : appDirs) {
        QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files);
        for (const QString& fileName : files) {
            QFile file(dir.filePath(fileName));
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
                continue;
            }

            QTextStream in(&file);
            bool inDesktopEntry = false;
            bool isApp = false;
            bool hidden = false;
            QString name;
            QString icon;

            while (!in.atEnd()) {
                const QString line = in.readLine().trimmed();
                if (line.isEmpty() || line.startsWith('#')) {
                    continue;
                }
                if (line.startsWith('[')) {
                    inDesktopEntry = (line == QStringLiteral("[Desktop Entry]"));
                    continue;
                }
                if (!inDesktopEntry) {
                    continue;
                }
                const int eq = line.indexOf('=');
                if (eq <= 0) {
                    continue;
                }
                const QString key = line.left(eq).trimmed();
                const QString val = line.mid(eq + 1).trimmed();
                if (key == QStringLiteral("Type")) {
                    isApp = (val == QStringLiteral("Application"));
                } else if (key == QStringLiteral("NoDisplay") || key == QStringLiteral("Hidden")) {
                    if (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0) {
                        hidden = true;
                    }
                } else if (key == QStringLiteral("Name") && name.isEmpty()) {
                    name = val;
                } else if (key == QStringLiteral("Icon") && icon.isEmpty()) {
                    icon = val;
                }
            }

            if (isApp && !hidden && !name.isEmpty() && !seenNames.contains(name)) {
                seenNames.insert(name);
                QVariantMap item;
                item.insert(QStringLiteral("name"), name);
                item.insert(QStringLiteral("iconUrl"), resolveAppIconUrl(icon));
                entries.append(item);
            }
        }
    }

    std::sort(entries.begin(), entries.end(), [](const QVariantMap& a, const QVariantMap& b) {
        return a.value(QStringLiteral("name")).toString().compare(
                   b.value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
    });

    desktopApps_.clear();
    const int limit = std::min(static_cast<int>(entries.size()), 16);
    for (int i = 0; i < limit; ++i) {
        desktopApps_.append(entries.at(i));
    }
}

} // namespace os::shell
