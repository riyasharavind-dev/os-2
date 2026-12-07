#include "UpdateChecker.hpp"
#include "os/common/Logger.hpp"

#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QUrl>

namespace os::shell {

namespace {
constexpr const char* kGitHubCommitsApi =
    "https://api.github.com/repos/riyasharavind-dev/os-2/commits/main";
} // namespace

UpdateChecker::UpdateChecker(bool enableAutoCheck, QObject* parent)
    : QObject(parent),
      installedVersion_(QStringLiteral(OS_BUILD_VERSION)),
      installedCommit_(QStringLiteral(OS_BUILD_COMMIT)),
      lastCheckedText_(QStringLiteral("Never")) {
    connect(&networkManager_, &QNetworkAccessManager::finished,
            this, &UpdateChecker::handleReply);

    if (enableAutoCheck) {
        // Periodic background check every 5 minutes
        periodicTimer_.setInterval(300000);
        connect(&periodicTimer_, &QTimer::timeout, this, &UpdateChecker::checkForUpdates);
        periodicTimer_.start();

        // Initial check shortly after startup
        QTimer::singleShot(4000, this, &UpdateChecker::checkForUpdates);
    }
}

QString UpdateChecker::installedCommitShort() const {
    if (installedCommit_.isEmpty() || installedCommit_ == QStringLiteral("unknown")) {
        return QStringLiteral("unknown");
    }
    return installedCommit_.left(7);
}

QString UpdateChecker::latestCommitShort() const {
    if (latestCommit_.isEmpty()) {
        return QStringLiteral("—");
    }
    return latestCommit_.left(7);
}

QString UpdateChecker::statusText() const {
    if (checking_) {
        return QStringLiteral("Checking for updates...");
    }
    if (!errorMessage_.isEmpty() && latestCommit_.isEmpty()) {
        return QStringLiteral("Unable to check for updates");
    }
    return updateAvailable_
               ? QStringLiteral("Update Available")
               : QStringLiteral("Your OS is up to date");
}

void UpdateChecker::checkForUpdates() {
    if (checking_) {
        return;
    }

    checking_ = true;
    errorMessage_.clear();
    emit stateChanged();

    QNetworkRequest request{QUrl{QString::fromLatin1(kGitHubCommitsApi)}};
    request.setRawHeader("User-Agent", "ProjectOS-UpdateChecker/0.1");
    request.setRawHeader("Accept", "application/vnd.github+json");
    request.setTransferTimeout(10000);

    networkManager_.get(request);
}

void UpdateChecker::handleReply(QNetworkReply* reply) {
    reply->deleteLater();
    checking_ = false;
    lastCheckedText_ = QLocale::c().toString(
        QDateTime::currentDateTime(), QStringLiteral("MMM d, yyyy  h:mm AP"));

    if (reply->error() != QNetworkReply::NoError) {
        errorMessage_ = reply->errorString();
        common::Logger::warn("UpdateChecker",
                             "GitHub check failed: " + errorMessage_.toStdString());
        emit stateChanged();
        return;
    }

    const QByteArray payload = reply->readAll();
    const QJsonDocument doc = QJsonDocument::fromJson(payload);
    if (!doc.isObject()) {
        errorMessage_ = QStringLiteral("Invalid response from GitHub.");
        emit stateChanged();
        return;
    }

    const QJsonObject root = doc.object();
    const QString sha = root.value(QStringLiteral("sha")).toString().trimmed();
    if (sha.isEmpty()) {
        errorMessage_ = QStringLiteral("Missing commit SHA in response.");
        emit stateChanged();
        return;
    }

    const QJsonObject commitObj = root.value(QStringLiteral("commit")).toObject();
    const QString fullMessage = commitObj.value(QStringLiteral("message")).toString();
    const QString firstLine = fullMessage.section('\n', 0, 0).trimmed();
    const QJsonObject committerObj = commitObj.value(QStringLiteral("committer")).toObject();
    const QJsonObject authorObj = commitObj.value(QStringLiteral("author")).toObject();

    latestCommit_ = sha;
    latestCommitMessage_ = firstLine;
    latestCommitAuthor_ = authorObj.value(QStringLiteral("name")).toString();

    const QString isoDate = committerObj.value(QStringLiteral("date")).toString();
    const QDateTime parsedDate = QDateTime::fromString(isoDate, Qt::ISODate);
    latestCommitDate_ = parsedDate.isValid()
                            ? QLocale::c().toString(parsedDate.toLocalTime(),
                                                    QStringLiteral("MMM d, yyyy  h:mm AP"))
                            : isoDate;

    const bool knownInstalled = !installedCommit_.isEmpty() &&
                                installedCommit_ != QStringLiteral("unknown");
    updateAvailable_ = knownInstalled
                           ? (sha.compare(installedCommit_, Qt::CaseInsensitive) != 0)
                           : true;

    common::Logger::info("UpdateChecker",
                         "Checked main: installed=" + installedCommitShort().toStdString() +
                         ", latest=" + latestCommitShort().toStdString() +
                         ", updateAvailable=" + (updateAvailable_ ? "true" : "false"));

    emit stateChanged();

    if (updateAvailable_ && lastNotifiedCommit_ != sha) {
        lastNotifiedCommit_ = sha;
        emit newUpdateDetected();
    }
}

} // namespace os::shell
