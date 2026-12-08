#include "UpdateChecker.hpp"
#include "os/common/Logger.hpp"

#include <QDateTime>
#include <QFileInfo>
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
constexpr const char* kUpdateHelperPath = "/usr/local/bin/os-apply-update";
} // namespace

UpdateChecker::UpdateChecker(bool enableAutoCheck, QObject* parent)
    : QObject(parent),
      installedVersion_(QStringLiteral(OS_BUILD_VERSION)),
      installedCommit_(QStringLiteral(OS_BUILD_COMMIT)),
      lastCheckedText_(QStringLiteral("Never")) {
    connect(&networkManager_, &QNetworkAccessManager::finished,
            this, &UpdateChecker::handleReply);

    if (enableAutoCheck) {
        // Check every 60 seconds so newly pushed updates trigger a popup promptly
        periodicTimer_.setInterval(60000);
        connect(&periodicTimer_, &QTimer::timeout, this, &UpdateChecker::checkForUpdates);
        periodicTimer_.start();

        // Initial check shortly after desktop startup
        QTimer::singleShot(3000, this, &UpdateChecker::checkForUpdates);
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
    if (updating_) {
        return QStringLiteral("Updating OS...");
    }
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
    if (checking_ || updating_) {
        return;
    }

    checking_ = true;
    errorMessage_.clear();
    emit stateChanged();

    QNetworkRequest request{QUrl{QString::fromLatin1(kGitHubCommitsApi)}};
    request.setRawHeader("User-Agent", "ProjectOS-UpdateChecker/0.1");
    request.setRawHeader("Accept", "application/vnd.github+json");
    if (!lastEtag_.isEmpty()) {
        request.setRawHeader("If-None-Match", lastEtag_.toUtf8());
    }
    request.setTransferTimeout(10000);

    networkManager_.get(request);
}

void UpdateChecker::handleReply(QNetworkReply* reply) {
    reply->deleteLater();
    lastCheckedText_ = QLocale::c().toString(
        QDateTime::currentDateTime(), QStringLiteral("MMM d, yyyy  h:mm AP"));

    const int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    if (statusCode == 304) {
        checking_ = false;
        errorMessage_.clear();
        emit stateChanged();
        return;
    }

    if (reply->error() != QNetworkReply::NoError) {
        common::Logger::warn("UpdateChecker",
                             "GitHub API check failed (" + reply->errorString().toStdString() +
                             "); falling back to git ls-remote");
        fallbackGitLsRemote();
        return;
    }

    checking_ = false;
    const QByteArray etag = reply->rawHeader("ETag");
    if (!etag.isEmpty()) {
        lastEtag_ = QString::fromUtf8(etag);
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

void UpdateChecker::fallbackGitLsRemote() {
    auto* proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc](int exitCode, QProcess::ExitStatus exitStatus) {
        proc->deleteLater();
        checking_ = false;

        if (exitStatus != QProcess::NormalExit || exitCode != 0) {
            errorMessage_ = QStringLiteral("Unable to reach GitHub.");
            emit stateChanged();
            return;
        }

        const QString out = QString::fromUtf8(proc->readAllStandardOutput()).trimmed();
        const QString sha = out.section('\t', 0, 0).trimmed();
        if (sha.size() < 7) {
            errorMessage_ = QStringLiteral("Invalid response from GitHub.");
            emit stateChanged();
            return;
        }

        errorMessage_.clear();
        latestCommit_ = sha;
        const bool knownInstalled = !installedCommit_.isEmpty() &&
                                    installedCommit_ != QStringLiteral("unknown");
        updateAvailable_ = knownInstalled
                               ? (sha.compare(installedCommit_, Qt::CaseInsensitive) != 0)
                               : true;

        emit stateChanged();
        if (updateAvailable_ && lastNotifiedCommit_ != sha) {
            lastNotifiedCommit_ = sha;
            emit newUpdateDetected();
        }
    });

    proc->start(QStringLiteral("git"),
                {QStringLiteral("ls-remote"),
                 QStringLiteral("https://github.com/riyasharavind-dev/os-2.git"),
                 QStringLiteral("refs/heads/main")});
}

void UpdateChecker::installUpdate() {
    if (updating_ || checking_) {
        return;
    }
    if (!QFileInfo::exists(QString::fromLatin1(kUpdateHelperPath))) {
        errorMessage_ = QStringLiteral("Update helper not installed. Run sudo ./scripts/install.sh once.");
        emit stateChanged();
        return;
    }

    errorMessage_.clear();
    lastInstallErrorLine_.clear();
    updating_ = true;
    updateProgress_ = 0.05;
    updateStageText_ = QStringLiteral("Preparing update...");
    emit stateChanged();

    if (installProcess_) {
        installProcess_->deleteLater();
        installProcess_ = nullptr;
    }

    installProcess_ = new QProcess(this);
    installProcess_->setProcessChannelMode(QProcess::MergedChannels);
    connect(installProcess_, &QProcess::readyReadStandardOutput,
            this, &UpdateChecker::handleInstallOutput);
    connect(installProcess_,
            QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, &UpdateChecker::handleInstallFinished);

    installProcess_->start(QStringLiteral("sudo"),
                           {QStringLiteral("-n"), QString::fromLatin1(kUpdateHelperPath)});
}

void UpdateChecker::handleInstallOutput() {
    if (!installProcess_) {
        return;
    }
    const QString chunk = QString::fromUtf8(installProcess_->readAllStandardOutput());
    const QStringList lines = chunk.split('\n', Qt::SkipEmptyParts);
    for (const QString& rawLine : lines) {
        const QString line = rawLine.trimmed();
        if (line.startsWith(QStringLiteral("[STAGE:"))) {
            const int endBracket = line.indexOf(']');
            if (endBracket > 7) {
                bool ok = false;
                const int pct = line.mid(7, endBracket - 7).toInt(&ok);
                if (ok) {
                    updateProgress_ = qBound(0.0, pct / 100.0, 1.0);
                }
                updateStageText_ = line.mid(endBracket + 1).trimmed();
                emit stateChanged();
            }
        } else if (!line.isEmpty()) {
            lastInstallErrorLine_ = line;
        }
    }
}

void UpdateChecker::handleInstallFinished(int exitCode, QProcess::ExitStatus exitStatus) {
    updating_ = false;
    if (exitStatus != QProcess::NormalExit || exitCode != 0) {
        errorMessage_ = lastInstallErrorLine_.isEmpty()
                            ? QStringLiteral("Update failed (exit %1). Previous OS version preserved.")
                                  .arg(exitCode)
                            : QStringLiteral("Update failed (exit %1): %2")
                                  .arg(exitCode)
                                  .arg(lastInstallErrorLine_);
        updateStageText_.clear();
        common::Logger::error("UpdateChecker", errorMessage_.toStdString());
        emit stateChanged();
        return;
    }

    updateProgress_ = 1.0;
    updateStageText_ = QStringLiteral("Update installed.");
    updateAvailable_ = false;
    emit stateChanged();
}

} // namespace os::shell
