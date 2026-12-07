#pragma once

#include "os/session/SessionManager.hpp"
#include "os/wallpaper/WallpaperManager.hpp"

#include <QObject>
#include <QString>
#include <memory>

namespace os::shell {

struct ShellConfig {
    QString osName = "Project OS";
    QString logoUrl = "qrc:/assets/logo.png";
    int bootMinDurationMs = 1500;
    QString pamService = "os-login";
    QString initialStage = "boot";
    QString initialUsername;
    int authFd = -1;
};

/**
 * @brief Bridges the Boot -> Login -> Desktop QML state machine with native C++ services.
 */
class ShellController : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString stage READ stage NOTIFY stageChanged)
    Q_PROPERTY(QString osName READ osName CONSTANT)
    Q_PROPERTY(QString logoUrl READ logoUrl CONSTANT)
    Q_PROPERTY(int bootMinDurationMs READ bootMinDurationMs CONSTANT)
    Q_PROPERTY(QString wallpaperUrl READ wallpaperUrl CONSTANT)
    Q_PROPERTY(QString wallpaperBackgroundColor READ wallpaperBackgroundColor CONSTANT)
    Q_PROPERTY(QString activeUsername READ activeUsername NOTIFY activeUsernameChanged)
    Q_PROPERTY(QString authError READ authError NOTIFY authErrorChanged)
    Q_PROPERTY(bool authenticating READ authenticating NOTIFY authenticatingChanged)

public:
    ShellController(ShellConfig shellConfig,
                    os::wallpaper::WallpaperManager wallpaperManager,
                    QObject* parent = nullptr);
    ~ShellController() override;

    QString stage() const { return stage_; }
    QString osName() const { return shellConfig_.osName; }
    QString logoUrl() const { return shellConfig_.logoUrl; }
    int bootMinDurationMs() const { return shellConfig_.bootMinDurationMs; }
    QString wallpaperUrl() const;
    QString wallpaperBackgroundColor() const;
    QString activeUsername() const { return activeUsername_; }
    QString authError() const { return authError_; }
    bool authenticating() const { return authenticating_; }

    Q_INVOKABLE void finishBoot();
    Q_INVOKABLE void attemptLogin(const QString& username, const QString& password);
    Q_INVOKABLE void clearAuthError();
    Q_INVOKABLE void logout();

signals:
    void stageChanged();
    void activeUsernameChanged();
    void authErrorChanged();
    void authenticatingChanged();

private:
    void setStage(const QString& nextStage);
    void setAuthError(const QString& message);
    void setAuthenticating(bool busy);

    ShellConfig shellConfig_;
    os::wallpaper::WallpaperManager wallpaperManager_;
    std::unique_ptr<os::session::SessionManager> sessionManager_;

    QString stage_ = "boot";
    QString activeUsername_;
    QString authError_;
    bool authenticating_ = false;
};

} // namespace os::shell
