#include "ShellController.hpp"
#include "AuthIpc.hpp"
#include "os/common/Logger.hpp"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QLocale>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QSysInfo>
#include <ctime>
#include <pwd.h>
#include <unistd.h>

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

    if (stage_ == QStringLiteral("desktop")) {
        const QString cfgPath =
            QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) +
            QStringLiteral("/os/desktop-wallpaper.conf");
        QSettings settings(cfgPath, QSettings::IniFormat);
        const QString saved = settings.value(QStringLiteral("wallpaper/path")).toString();
        if (!saved.isEmpty()) {
            wallpaperManager_.setWallpaperPath(saved.toStdString());
        }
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

bool ShellController::setDesktopWallpaper(const QString& filePath) {
    const QString clean = filePath.trimmed();
    if (!wallpaperManager_.setWallpaperPath(clean.toStdString())) {
        return false;
    }
    const QString cfgPath =
        QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) +
        QStringLiteral("/os/desktop-wallpaper.conf");
    QDir().mkpath(QFileInfo(cfgPath).absolutePath());
    QSettings settings(cfgPath, QSettings::IniFormat);
    settings.setValue(QStringLiteral("wallpaper/path"), clean);
    settings.sync();
    emit wallpaperUrlChanged();
    return true;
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

void ShellController::lockScreen() {
    if (stage_ == QStringLiteral("desktop") && !locked_) {
        setAuthError(QString());
        locked_ = true;
        emit lockedChanged();
        common::Logger::info("ShellController", "Screen locked");
    }
}

void ShellController::attemptUnlock(const QString& password) {
    if (!locked_ || authenticating_) {
        return;
    }
    if (password.isEmpty()) {
        setAuthError(QStringLiteral("Please enter your password."));
        return;
    }

    setAuthError(QString());
    setAuthenticating(true);

    if (shellConfig_.authFd >= 0) {
        std::string userStr = activeUsername_.toStdString();
        std::string passStr = password.toStdString();
        bool sent = ipc::sendString(shellConfig_.authFd, userStr) &&
                    ipc::sendString(shellConfig_.authFd, passStr);
        ipc::wipeString(passStr);

        std::string reply;
        bool gotReply = sent && ipc::recvString(shellConfig_.authFd, reply);
        setAuthenticating(false);

        if (!gotReply) {
            setAuthError(QStringLiteral("Authentication service unavailable."));
            return;
        }
        if (reply != "OK") {
            const std::string prefix = "ERR:";
            std::string errText = reply.rfind(prefix, 0) == 0
                                      ? reply.substr(prefix.size())
                                      : "Incorrect password.";
            setAuthError(QString::fromStdString(errText));
            return;
        }

        locked_ = false;
        emit lockedChanged();
        common::Logger::info("ShellController", "Screen unlocked via PAM");
        return;
    }

    // Standalone fallback (no supervisor authFd)
    os::auth::PamAuthenticator authenticator(shellConfig_.pamService.toStdString());
    auto res = authenticator.authenticate(activeUsername_.toStdString(), password.toStdString());
    setAuthenticating(false);
    if (!res.authenticated) {
        setAuthError(QString::fromStdString(
            res.errorMessage.empty() ? "Incorrect password." : res.errorMessage));
        return;
    }
    locked_ = false;
    emit lockedChanged();
}

bool ShellController::completeBiometricUnlock() {
    if (!locked_ || authenticating_) {
        return false;
    }

    setAuthError(QString());
    setAuthenticating(true);

    if (shellConfig_.authFd >= 0) {
        const std::string req = std::string("\x01BIO:") + activeUsername_.toStdString();
        const bool sent = ipc::sendString(shellConfig_.authFd, req) &&
                          ipc::sendString(shellConfig_.authFd, std::string());
        std::string reply;
        const bool gotReply = sent && ipc::recvString(shellConfig_.authFd, reply);
        setAuthenticating(false);

        if (!gotReply) {
            setAuthError(QStringLiteral("Authentication service unavailable."));
            return false;
        }
        if (reply != "OK") {
            const std::string prefix = "ERR:";
            const std::string errText = reply.rfind(prefix, 0) == 0
                                            ? reply.substr(prefix.size())
                                            : "Biometric unlock rejected.";
            setAuthError(QString::fromStdString(errText));
            return false;
        }

        locked_ = false;
        emit lockedChanged();
        common::Logger::info("ShellController", "Screen unlocked via trusted biometric + PAM account check");
        return true;
    }

    os::auth::PamAuthenticator pam(shellConfig_.pamService.toStdString());
    std::string acctErr;
    const bool ok = pam.verifyAccount(activeUsername_.toStdString(), &acctErr);
    setAuthenticating(false);
    if (!ok) {
        setAuthError(QString::fromStdString(
            acctErr.empty() ? "Account verification failed." : acctErr));
        return false;
    }

    locked_ = false;
    emit lockedChanged();
    common::Logger::info("ShellController", "Screen unlocked via biometric + PAM account check");
    return true;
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
    const QLocale loc = QLocale::c();
    const QString formatted = loc.toString(now, QStringLiteral("ddd MMM d  h:mm AP"));
    const QString nextTime = loc.toString(now, QStringLiteral("h:mm AP"));
    const QString nextTimeSec = loc.toString(now, QStringLiteral("h:mm:ss AP"));
    const QString nextTime24 = loc.toString(now, QStringLiteral("H:mm"));
    const QString nextTime24Sec = loc.toString(now, QStringLiteral("H:mm:ss"));
    const QString nextDate = loc.toString(now, QStringLiteral("MMMM d"));
    const QString nextDateDayFirst = loc.toString(now, QStringLiteral("d MMMM"));
    const QString nextDateFull = loc.toString(now, QStringLiteral("MMMM d, yyyy"));
    const QString nextWeekday = loc.toString(now, QStringLiteral("dddd"));

    if (dateTimeText_ != formatted || clockTimeWithSecondsText_ != nextTimeSec ||
        clockTime24Text_ != nextTime24 || clockTime24WithSecondsText_ != nextTime24Sec ||
        clockDateText_ != nextDate || clockDateDayFirstText_ != nextDateDayFirst ||
        clockDateFullText_ != nextDateFull || clockWeekdayText_ != nextWeekday) {
        dateTimeText_ = formatted;
        clockTimeText_ = nextTime;
        clockTimeWithSecondsText_ = nextTimeSec;
        clockTime24Text_ = nextTime24;
        clockTime24WithSecondsText_ = nextTime24Sec;
        clockDateText_ = nextDate;
        clockDateDayFirstText_ = nextDateDayFirst;
        clockDateFullText_ = nextDateFull;
        clockWeekdayText_ = nextWeekday;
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

QString ShellController::userAccountDetails() const {
    const uid_t uid = getuid();
    struct passwd* pw = getpwuid(uid);
    const QString user = (pw && pw->pw_name)
                             ? QString::fromUtf8(pw->pw_name)
                             : (activeUsername_.isEmpty() ? QStringLiteral("unknown") : activeUsername_);
    const QString home = (pw && pw->pw_dir) ? QString::fromUtf8(pw->pw_dir) : QStringLiteral("/");
    const QString sh = (pw && pw->pw_shell) ? QString::fromUtf8(pw->pw_shell) : QStringLiteral("/bin/sh");
    return QStringLiteral("User: %1\nUID: %2  •  GID: %3\nHome: %4\nShell: %5")
        .arg(user)
        .arg(uid)
        .arg(pw ? pw->pw_gid : getgid())
        .arg(home, sh);
}

QString ShellController::executePowerAction(const QString& action) {
    if (action != QStringLiteral("reboot") &&
        action != QStringLiteral("poweroff") &&
        action != QStringLiteral("suspend")) {
        return QStringLiteral("Invalid power action.");
    }

    QString systemctlPath = QStandardPaths::findExecutable(QStringLiteral("systemctl"));
    if (systemctlPath.isEmpty()) {
        systemctlPath = QStringLiteral("/bin/systemctl");
    }

    common::Logger::info("ShellController",
                         "Executing power action: " + action.toStdString());

    if (action != QStringLiteral("suspend") && sessionManager_) {
        sessionManager_->endSession();
    }

    int rc = QProcess::execute(systemctlPath, {action});
    if (rc == 0) {
        return {};
    }

    // Fallback to non-interactive sudo if configured by install.sh
    const QString sudoPath = QStandardPaths::findExecutable(QStringLiteral("sudo"));
    if (!sudoPath.isEmpty()) {
        rc = QProcess::execute(sudoPath, {QStringLiteral("-n"), systemctlPath, action});
        if (rc == 0) {
            return {};
        }
    }

    const QString err = QStringLiteral("Permission denied for '%1'. Run sudo ./scripts/install.sh to authorize power actions.")
                            .arg(action);
    common::Logger::warn("ShellController", err.toStdString());
    return err;
}

QString ShellController::powerCapabilitiesSummary() const {
    QString systemctlPath = QStandardPaths::findExecutable(QStringLiteral("systemctl"));
    if (systemctlPath.isEmpty()) {
        systemctlPath = QStringLiteral("/bin/systemctl");
    }
    const bool hasSystemctl = QStandardPaths::findExecutable(QStringLiteral("systemctl")).isEmpty() == false;
    const bool canSudoReboot = (QProcess::execute(
                                    QStringLiteral("sudo"),
                                    {QStringLiteral("-n"), QStringLiteral("-l"), systemctlPath, QStringLiteral("reboot")}) == 0);
    return QStringLiteral("Power Backend: systemd (%1)\nRestart / Shut Down / Sleep: %2")
        .arg(hasSystemctl ? QStringLiteral("available") : QStringLiteral("unavailable"),
             canSudoReboot ? QStringLiteral("authorized") : QStringLiteral("requires sudoers/polkit authorization"));
}

} // namespace os::shell
