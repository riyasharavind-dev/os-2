#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>

namespace os::shell {

/**
 * @brief Checks GitHub main for newer OS commits and coordinates safe update installation.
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
    Q_PROPERTY(double updateProgress READ updateProgress NOTIFY stateChanged)
    Q_PROPERTY(QString updateStageText READ updateStageText NOTIFY stateChanged)

public:
    explicit UpdateChecker(bool enableAutoCheck = true, QObject* parent = nullptr);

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
    double updateProgress() const { return updateProgress_; }
    QString updateStageText() const { return updateStageText_; }

    Q_INVOKABLE void checkForUpdates();
    Q_INVOKABLE void installUpdate();

signals:
    void stateChanged();
    void newUpdateDetected();

private:
    void handleReply(class QNetworkReply* reply);
    void fallbackGitLsRemote();
    void handleInstallOutput();
    void handleInstallFinished(int exitCode, QProcess::ExitStatus exitStatus);

    QNetworkAccessManager networkManager_;
    QTimer periodicTimer_;
    QProcess* installProcess_ = nullptr;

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
    QString lastInstallErrorLine_;

    bool checking_ = false;
    bool updateAvailable_ = false;
    bool updating_ = false;
    double updateProgress_ = 0.0;
};

} // namespace os::shell
