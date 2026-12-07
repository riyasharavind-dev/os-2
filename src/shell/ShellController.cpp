#include "ShellController.hpp"
#include "AuthIpc.hpp"
#include "os/common/Logger.hpp"

#include <QCoreApplication>
#include <QDateTime>
#include <QLocale>
#include <QProcess>
#include <QStandardPaths>
#include <QSysInfo>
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

bool ShellController::launchTerminal() const {
    const QStringList candidates = {
        QStringLiteral("x-terminal-emulator"),
        QStringLiteral("gnome-terminal"),
        QStringLiteral("konsole"),
        QStringLiteral("xfce4-terminal"),
        QStringLiteral("foot"),
        QStringLiteral("kitty"),
        QStringLiteral("alacritty"),
        QStringLiteral("xterm")
    };
    for (const QString& term : candidates) {
        const QString exe = QStandardPaths::findExecutable(term);
        if (!exe.isEmpty()) {
            common::Logger::info("ShellController", "Launching terminal: " + exe.toStdString());
            return QProcess::startDetached(exe, {});
        }
    }
    common::Logger::warn("ShellController", "No terminal emulator found in PATH");
    return false;
}

QString ShellController::systemInfoSummary() const {
    return QStringLiteral("%1\nBase: %2\nKernel: %3 %4\nArchitecture: %5\nHost: %6")
        .arg(shellConfig_.osName,
             QSysInfo::prettyProductName(),
             QSysInfo::kernelType(),
             QSysInfo::kernelVersion(),
             QSysInfo::currentCpuArchitecture(),
             QSysInfo::machineHostName());
}

} // namespace os::shell
