#include "ShellController.hpp"
#include "os/common/Logger.hpp"

#include <unistd.h>

namespace os::shell {

ShellController::ShellController(ShellConfig shellConfig,
                                 os::wallpaper::WallpaperManager wallpaperManager,
                                 QObject* parent)
    : QObject(parent),
      shellConfig_(std::move(shellConfig)),
      wallpaperManager_(std::move(wallpaperManager)),
      sessionManager_(std::make_unique<os::session::SessionManager>(
          shellConfig_.pamService.toStdString())) {}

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

    std::string errorMsg;
    const bool ok = sessionManager_->beginSession(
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

} // namespace os::shell
