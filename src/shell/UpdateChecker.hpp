#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QTimer>

namespace os::shell {

/**
 * @brief Checks the GitHub main branch for newer OS commits without modifying system files.
 *
 * Designed as a modular update-detection layer that can later feed into a signed
 * OS package verification and installation pipeline.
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

    Q_INVOKABLE void checkForUpdates();

signals:
    void stateChanged();
    void newUpdateDetected();

private:
    void handleReply(class QNetworkReply* reply);

    QNetworkAccessManager networkManager_;
    QTimer periodicTimer_;

    QString installedVersion_;
    QString installedCommit_;
    QString latestCommit_;
    QString latestCommitMessage_;
    QString latestCommitAuthor_;
    QString latestCommitDate_;
    QString lastCheckedText_;
    QString errorMessage_;
    QString lastNotifiedCommit_;

    bool checking_ = false;
    bool updateAvailable_ = false;
};

} // namespace os::shell
