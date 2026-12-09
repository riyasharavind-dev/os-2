#pragma once

#include "os/session/SessionManager.hpp"
#include "os/wallpaper/WallpaperManager.hpp"

#include <QObject>
#include <QString>
#include <QTimer>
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
    Q_PROPERTY(QString wallpaperUrl READ wallpaperUrl NOTIFY wallpaperUrlChanged)
    Q_PROPERTY(QString wallpaperBackgroundColor READ wallpaperBackgroundColor CONSTANT)
    Q_PROPERTY(QString activeUsername READ activeUsername NOTIFY activeUsernameChanged)
    Q_PROPERTY(QString authError READ authError NOTIFY authErrorChanged)
    Q_PROPERTY(bool authenticating READ authenticating NOTIFY authenticatingChanged)
    Q_PROPERTY(bool locked READ locked NOTIFY lockedChanged)
    Q_PROPERTY(QString dateTimeText READ dateTimeText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockTimeText READ clockTimeText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockTimeWithSecondsText READ clockTimeWithSecondsText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockTime24Text READ clockTime24Text NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockTime24WithSecondsText READ clockTime24WithSecondsText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockDateText READ clockDateText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockDateDayFirstText READ clockDateDayFirstText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockDateFullText READ clockDateFullText NOTIFY dateTimeTextChanged)
    Q_PROPERTY(QString clockWeekdayText READ clockWeekdayText NOTIFY dateTimeTextChanged)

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
    bool locked() const { return locked_; }
    QString dateTimeText() const { return dateTimeText_; }
    QString clockTimeText() const { return clockTimeText_; }
    QString clockTimeWithSecondsText() const { return clockTimeWithSecondsText_; }
    QString clockTime24Text() const { return clockTime24Text_; }
    QString clockTime24WithSecondsText() const { return clockTime24WithSecondsText_; }
    QString clockDateText() const { return clockDateText_; }
    QString clockDateDayFirstText() const { return clockDateDayFirstText_; }
    QString clockDateFullText() const { return clockDateFullText_; }
    QString clockWeekdayText() const { return clockWeekdayText_; }

    Q_INVOKABLE void finishBoot();
    Q_INVOKABLE void attemptLogin(const QString& username, const QString& password);
    Q_INVOKABLE void lockScreen();
    Q_INVOKABLE void attemptUnlock(const QString& password);
    Q_INVOKABLE bool completeBiometricUnlock();
    Q_INVOKABLE void clearAuthError();
    Q_INVOKABLE void logout();
    Q_INVOKABLE bool setDesktopWallpaper(const QString& filePath);
    Q_INVOKABLE bool launchTerminal() const;
    Q_INVOKABLE QString systemInfoSummary() const;
    Q_INVOKABLE QString userAccountDetails() const;
    Q_INVOKABLE QString executePowerAction(const QString& action);
    Q_INVOKABLE QString powerCapabilitiesSummary() const;

signals:
    void stageChanged();
    void activeUsernameChanged();
    void authErrorChanged();
    void authenticatingChanged();
    void lockedChanged();
    void dateTimeTextChanged();
    void wallpaperUrlChanged();

private:
    void setStage(const QString& nextStage);
    void setAuthError(const QString& message);
    void setAuthenticating(bool busy);
    void updateSystemClock();

    ShellConfig shellConfig_;
    os::wallpaper::WallpaperManager wallpaperManager_;
    std::unique_ptr<os::session::SessionManager> sessionManager_;

    QString stage_ = "boot";
    QString activeUsername_;
    QString authError_;
    bool authenticating_ = false;
    bool locked_ = false;
    QString dateTimeText_;
    QString clockTimeText_;
    QString clockTimeWithSecondsText_;
    QString clockTime24Text_;
    QString clockTime24WithSecondsText_;
    QString clockDateText_;
    QString clockDateDayFirstText_;
    QString clockDateFullText_;
    QString clockWeekdayText_;
    QTimer clockTimer_;
};

} // namespace os::shell
