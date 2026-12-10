#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>
#include <QUrl>

#include <functional>

namespace os::shell {

class ShellController;

/**
 * @brief Checks GitHub main for newer OS commits, coordinates safe update
 *        installation, initiates controlled reboot when required, and verifies
 *        post-boot completion.
 */
class UpdateChecker : public QObject {
    Q_OBJECT

    Q_PROPERTY(QString installedVersion READ installedVersion CONSTANT)
    Q_PROPERTY(QString installedCommitShort READ installedCommitShort CONSTANT)
    Q_PROPERTY(QString latestCommitShort READ latestCommitShort NOTIFY stateChanged)
    Q_PROPERTY(QString latestCommitMessage READ latestCommitMessage NOTIFY stateChanged)
    Q_PROPERTY(QString latestCommitAuthor READ latestCommitAuthor NOTIFY stateChanged)
    Q_PROPERTY(QString latestCommitDate READ latestCommitDate NOTIFY stateChanged)
    Q_PROPERTY(QString lastCheckedText READ lastCheckedText NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY stateChanged)
    Q_PROPERTY(bool checking READ checking NOTIFY stateChanged)
    Q_PROPERTY(bool updateAvailable READ updateAvailable NOTIFY stateChanged)
    Q_PROPERTY(bool updating READ updating NOTIFY stateChanged)
    Q_PROPERTY(bool rebootRequired READ rebootRequired NOTIFY stateChanged)
    Q_PROPERTY(bool restarting READ restarting NOTIFY stateChanged)
    Q_PROPERTY(bool updateCompleted READ updateCompleted NOTIFY stateChanged)
    Q_PROPERTY(double updateProgress READ updateProgress NOTIFY stateChanged)
    Q_PROPERTY(QString updateStageText READ updateStageText NOTIFY stateChanged)
    Q_PROPERTY(QString downloadSizeText READ downloadSizeText NOTIFY stateChanged)
    Q_PROPERTY(QString estimatedSizeText READ estimatedSizeText NOTIFY stateChanged)
    Q_PROPERTY(QString healthStatusText READ healthStatusText NOTIFY stateChanged)
    Q_PROPERTY(QString rollbackStatusText READ rollbackStatusText NOTIFY stateChanged)
    Q_PROPERTY(QString logTailText READ logTailText NOTIFY stateChanged)
    Q_PROPERTY(QString updateHistoryText READ updateHistoryText NOTIFY stateChanged)
    Q_PROPERTY(QString logFilePath READ logFilePath CONSTANT)

public:
    enum class Phase {
        Idle,
        Checking,
        Downloading,
        Building,
        Testing,
        Installing,
        Verifying,
        RestartRequired,
        Restarting,
        Completed,
        Failed
    };
    Q_ENUM(Phase)

    explicit UpdateChecker(bool enableAutoCheck = true, QObject* parent = nullptr);

    void setShellController(ShellController* controller) { shellController_ = controller; }
    void setRebootCallback(std::function<QString()> callback) { rebootCallback_ = std::move(callback); }
    void setStateDir(const QString& dir) { stateDir_ = dir; }
    void setLogFileForTesting(const QString& path) { logFilePath_ = path; }
    void setInstalledCommitForTesting(const QString& commit) { installedCommit_ = commit; }
    void setApiUrlForTesting(const QUrl& url) { apiUrl_ = url; }
    void setGitExecutableForTesting(const QString& executable) { gitExecutable_ = executable; }

    QString installedVersion() const { return installedVersion_; }
    QString installedCommitShort() const;
    QString latestCommitShort() const;
    QString latestCommitMessage() const { return latestCommitMessage_; }
    QString latestCommitAuthor() const { return latestCommitAuthor_; }
    QString latestCommitDate() const { return latestCommitDate_; }
    QString lastCheckedText() const { return lastCheckedText_; }
    QString statusText() const;
    QString errorMessage() const { return errorMessage_; }
    bool checking() const { return checking_; }
    bool updateAvailable() const { return updateAvailable_; }
    bool updating() const { return updating_; }
    bool rebootRequired() const { return rebootRequired_; }
    bool restarting() const { return restarting_; }
    bool updateCompleted() const { return updateCompleted_; }
    double updateProgress() const { return updateProgress_; }
    QString updateStageText() const { return updateStageText_; }
    QString downloadSizeText() const { return downloadSizeText_; }
    QString estimatedSizeText() const { return estimatedSizeText_; }
    QString healthStatusText() const { return healthStatusText_; }
    QString rollbackStatusText() const { return rollbackStatusText_; }
    QString logTailText() const { return logTailText_; }
    QString updateHistoryText() const { return updateHistoryText_; }
    QString logFilePath() const;
    Phase phase() const { return phase_; }

    Q_INVOKABLE void checkForUpdates();
    Q_INVOKABLE void installUpdate();
    Q_INVOKABLE void triggerReboot();
    Q_INVOKABLE void refreshLogTail();

    void verifyPendingUpdateOnBoot();
    void processInstallLine(const QString& rawLine);
    void handleInstallFinished(int exitCode, QProcess::ExitStatus exitStatus);

signals:
    void stateChanged();
    void newUpdateDetected(const QString& commitShort, const QString& commitMessage);
    void updateCompletedAfterReboot();
    void rebootRequested();

private:
    void handleReply(class QNetworkReply* reply);
    void fallbackGitLsRemote();
    void handleInstallOutput();
    void refreshUpdateHistory();

    QNetworkAccessManager networkManager_;
    QTimer periodicTimer_;
    QProcess* installProcess_ = nullptr;
    ShellController* shellController_ = nullptr;
    std::function<QString()> rebootCallback_;

    QString stateDir_;
    QString installedVersion_;
    QString installedCommit_;
    QString latestCommit_;
    QString latestCommitMessage_;
    QString latestCommitAuthor_;
    QString latestCommitDate_;
    QString lastCheckedText_;
    QString errorMessage_;
    QString lastNotifiedCommit_;
    QString lastEtag_;
    QString updateStageText_;
    QString downloadSizeText_;
    QString estimatedSizeText_;
    QString lastStageLabel_;
    QString lastInstallErrorLine_;
    QString healthStatusText_;
    QString rollbackStatusText_;
    QString logTailText_;
    QString updateHistoryText_ = QStringLiteral("No update history available.");
    QString logFilePath_;
    QUrl apiUrl_;
    QString gitExecutable_ = QStringLiteral("git");

    Phase phase_ = Phase::Idle;
    bool checking_ = false;
    bool updateAvailable_ = false;
    bool updating_ = false;
    bool rebootRequired_ = false;
    bool restarting_ = false;
    bool updateCompleted_ = false;
    bool rollbackFailed_ = false;
    double updateProgress_ = 0.0;
};

} // namespace os::shell
