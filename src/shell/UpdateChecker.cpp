#include "UpdateChecker.hpp"
#include "ShellController.hpp"
#include "os/common/Logger.hpp"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QStandardPaths>
#include <QStringList>
#include <QTextStream>
#include <QUrl>

namespace os::shell {

namespace {

QString formatByteSize(qint64 bytes) {
    if (bytes <= 0) {
        return QStringLiteral("0 KB");
    }
    if (bytes < 1024LL * 1024LL) {
        return QStringLiteral("%1 KB").arg(qMax<qint64>(1, bytes / 1024));
    }
    if (bytes < 1024LL * 1024LL * 1024LL) {
        return QStringLiteral("%1 MB").arg(static_cast<double>(bytes) / (1024.0 * 1024.0), 0, 'f', 1);
    }
    return QStringLiteral("%1 GB").arg(static_cast<double>(bytes) / (1024.0 * 1024.0 * 1024.0), 0, 'f', 2);
}

constexpr const char* kGitHubCommitsApi =
    "https://api.github.com/repos/riyasharavind-dev/os-2/commits/main";
constexpr const char* kDefaultStateDir = "/var/lib/os-update";
constexpr const char* kDefaultLogFile = "/var/log/os-update.log";

QString resolveUpdateHelperPath() {
    for (const char* candidate : {"/usr/local/bin/os-apply-update", "/usr/bin/os-apply-update"}) {
        const QString path = QString::fromLatin1(candidate);
        if (QFileInfo::exists(path)) {
            return path;
        }
    }
    return QStandardPaths::findExecutable(QStringLiteral("os-apply-update"));
}
} // namespace

UpdateChecker::UpdateChecker(bool enableAutoCheck, QObject* parent)
    : QObject(parent),
      stateDir_(QString::fromLatin1(kDefaultStateDir)),
      installedVersion_(QStringLiteral(OS_BUILD_VERSION)),
      installedCommit_(QStringLiteral(OS_BUILD_COMMIT)),
      lastCheckedText_(QStringLiteral("Never")),
      healthStatusText_(QStringLiteral("Not checked")),
      logFilePath_(QString::fromLatin1(kDefaultLogFile)),
      apiUrl_(QUrl(QString::fromLatin1(kGitHubCommitsApi))) {
    connect(&networkManager_, &QNetworkAccessManager::finished,
            this, &UpdateChecker::handleReply);
    refreshUpdateHistory();

    if (enableAutoCheck) {
        QTimer::singleShot(1500, this, &UpdateChecker::verifyPendingUpdateOnBoot);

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

QString UpdateChecker::logFilePath() const {
    return logFilePath_.isEmpty() ? QString::fromLatin1(kDefaultLogFile) : logFilePath_;
}

void UpdateChecker::refreshLogTail() {
    QFile f(logFilePath());
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        logTailText_ = QStringLiteral("Update log not readable at %1").arg(logFilePath());
        refreshUpdateHistory();
        emit stateChanged();
        return;
    }
    const QStringList allLines = QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'));
    const int start = qMax(0, allLines.size() - 60);
    logTailText_ = allLines.mid(start).join(QLatin1Char('\n')).trimmed();
    refreshUpdateHistory();
    emit stateChanged();
}

void UpdateChecker::refreshUpdateHistory() {
    QFile f(logFilePath());
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        updateHistoryText_ = QStringLiteral("No update history is available.");
        return;
    }

    constexpr qint64 maxHistoryBytes = 64 * 1024;
    if (f.size() > maxHistoryBytes) {
        f.seek(f.size() - maxHistoryBytes);
    }
    const QStringList lines = QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'));
    QStringList events;
    for (const QString& line : lines) {
        const QString trimmed = line.trimmed();
        if (trimmed.contains(QStringLiteral("[OS-UPDATE] Started")) ||
            trimmed.contains(QStringLiteral("[OS-UPDATE] Target commit:")) ||
            trimmed.contains(QStringLiteral("[OS-UPDATE] Finished cleanly")) ||
            trimmed.contains(QStringLiteral("[OS-UPDATE] Update aborted")) ||
            trimmed.contains(QStringLiteral("[OS-UPDATE] Installation failed")) ||
            trimmed.contains(QStringLiteral("[OS-UPDATE] CRITICAL:")) ||
            trimmed.contains(QStringLiteral("[ROLLBACK]")) ||
            trimmed.startsWith(QStringLiteral("Error:"))) {
            events.append(trimmed);
        }
    }

    const int start = qMax(0, events.size() - 12);
    updateHistoryText_ = events.mid(start).join(QLatin1Char('\n'));
    if (updateHistoryText_.isEmpty()) {
        updateHistoryText_ = QStringLiteral("No update history is available.");
    }
}

QString UpdateChecker::statusText() const {
    switch (phase_) {
    case Phase::Checking:
        return QStringLiteral("Checking for updates...");
    case Phase::Downloading:
        return QStringLiteral("Downloading update...");
    case Phase::Building:
        return QStringLiteral("Building update...");
    case Phase::Testing:
        return QStringLiteral("Testing update...");
    case Phase::Installing:
        return QStringLiteral("Installing update...");
    case Phase::Verifying:
        return QStringLiteral("Verifying update...");
    case Phase::RestartRequired:
        return QStringLiteral("Restart required");
    case Phase::Restarting:
        return QStringLiteral("Restarting...");
    case Phase::Completed:
        return QStringLiteral("Update completed");
    case Phase::Failed:
        return QStringLiteral("Update failed");
    case Phase::Idle:
    default:
        break;
    }

    if (updating_) {
        return QStringLiteral("Installing update...");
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
    if (checking_ || updating_ || restarting_) {
        return;
    }

    checking_ = true;
    phase_ = Phase::Checking;
    errorMessage_.clear();
    emit stateChanged();

    QNetworkRequest request{apiUrl_};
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
        if (!updating_ && !restarting_) {
            phase_ = updateCompleted_ ? Phase::Completed : Phase::Idle;
        }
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
    if (!updating_ && !restarting_) {
        phase_ = updateCompleted_ ? Phase::Completed : Phase::Idle;
    }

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

    if (updateAvailable_) {
        updateCompleted_ = false;
        if (phase_ == Phase::Completed) {
            phase_ = Phase::Idle;
        }
    }

    common::Logger::info("UpdateChecker",
                         "Checked main: installed=" + installedCommitShort().toStdString() +
                         ", latest=" + latestCommitShort().toStdString() +
                         ", updateAvailable=" + (updateAvailable_ ? "true" : "false"));

    emit stateChanged();

    if (updateAvailable_ && lastNotifiedCommit_ != sha) {
        lastNotifiedCommit_ = sha;
        emit newUpdateDetected(latestCommitShort(), latestCommitMessage_);
    }
}

void UpdateChecker::fallbackGitLsRemote() {
    auto* proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc](int exitCode, QProcess::ExitStatus exitStatus) {
        proc->deleteLater();
        checking_ = false;
        if (!updating_ && !restarting_) {
            phase_ = updateCompleted_ ? Phase::Completed : Phase::Idle;
        }

        const bool timedOut = proc->property("updateCheckTimedOut").toBool();
        if (exitStatus != QProcess::NormalExit || exitCode != 0) {
            errorMessage_ = timedOut
                                ? QStringLiteral("GitHub API and git fallback timed out.")
                                : QStringLiteral("Unable to reach GitHub (API and git fallback failed).");
            common::Logger::warn("UpdateChecker", errorMessage_.toStdString());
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
        latestCommitMessage_.clear();
        latestCommitAuthor_.clear();
        latestCommitDate_.clear();
        const bool knownInstalled = !installedCommit_.isEmpty() &&
                                    installedCommit_ != QStringLiteral("unknown");
        updateAvailable_ = knownInstalled
                               ? (sha.compare(installedCommit_, Qt::CaseInsensitive) != 0)
                               : true;
        if (updateAvailable_) {
            updateCompleted_ = false;
            if (phase_ == Phase::Completed) {
                phase_ = Phase::Idle;
            }
        }

        emit stateChanged();
        if (updateAvailable_ && lastNotifiedCommit_ != sha) {
            lastNotifiedCommit_ = sha;
            emit newUpdateDetected(latestCommitShort(), latestCommitMessage_);
        }
    });

    connect(proc, &QProcess::errorOccurred, this,
            [this, proc](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart) {
            return;
        }

        const QString processError = proc->errorString();
        proc->deleteLater();
        checking_ = false;
        if (!updating_ && !restarting_) {
            phase_ = updateCompleted_ ? Phase::Completed : Phase::Idle;
        }
        errorMessage_ = QStringLiteral("GitHub API check failed and git fallback could not start: %1")
                            .arg(processError);
        common::Logger::warn("UpdateChecker", errorMessage_.toStdString());
        emit stateChanged();
    });

    QTimer::singleShot(15000, proc, [proc]() {
        if (proc->state() != QProcess::NotRunning) {
            proc->setProperty("updateCheckTimedOut", true);
            proc->kill();
        }
    });

    proc->start(gitExecutable_,
                {QStringLiteral("ls-remote"),
                 QStringLiteral("https://github.com/riyasharavind-dev/os-2.git"),
                 QStringLiteral("refs/heads/main")});
}

void UpdateChecker::installUpdate() {
    if (updating_ || checking_ || restarting_) {
        return;
    }
    const QString helperPath = resolveUpdateHelperPath();
    if (helperPath.isEmpty()) {
        phase_ = Phase::Failed;
        errorMessage_ = QStringLiteral("Update helper not installed. Run sudo ./scripts/install.sh once.");
        emit stateChanged();
        return;
    }

    errorMessage_.clear();
    downloadSizeText_.clear();
    estimatedSizeText_.clear();
    lastStageLabel_.clear();
    lastInstallErrorLine_.clear();
    updating_ = true;
    rebootRequired_ = false;
    restarting_ = false;
    updateCompleted_ = false;
    rollbackFailed_ = false;
    phase_ = Phase::Downloading;
    updateProgress_ = 0.05;
    updateStageText_ = QStringLiteral("Preparing update...");
    emit stateChanged();

    if (installProcess_) {
        installProcess_->deleteLater();
        installProcess_ = nullptr;
    }

    installProcess_ = new QProcess(this);
    installProcess_->setProcessChannelMode(QProcess::MergedChannels);

    QStringList helperArgs{QStringLiteral("-n"), helperPath};
    if (!latestCommit_.isEmpty()) {
        helperArgs << QStringLiteral("--expected-commit") << latestCommit_;
    }

    connect(installProcess_, &QProcess::readyReadStandardOutput,
            this, &UpdateChecker::handleInstallOutput);
    connect(installProcess_,
            QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, &UpdateChecker::handleInstallFinished);
    connect(installProcess_, &QProcess::errorOccurred, this,
            [this](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart || !updating_) {
            return;
        }
        updating_ = false;
        phase_ = Phase::Failed;
        rebootRequired_ = false;
        restarting_ = false;
        updateCompleted_ = false;
        rollbackFailed_ = false;
        refreshUpdateHistory();
        errorMessage_ = QStringLiteral("Unable to start the update helper: %1")
                            .arg(installProcess_->errorString());
        updateStageText_ = QStringLiteral("Update failed before installation.");
        common::Logger::error("UpdateChecker", errorMessage_.toStdString());
        emit stateChanged();
    });

    installProcess_->start(QStringLiteral("sudo"), helperArgs);
}

void UpdateChecker::processInstallLine(const QString& rawLine) {
    const QString line = rawLine.trimmed();
    if (line.isEmpty()) {
        return;
    }

    if (line.startsWith(QStringLiteral("[REBOOT_REQUIRED:"))) {
        const int endBracket = line.indexOf(']');
        if (endBracket > 17) {
            const QString val = line.mid(17, endBracket - 17).trimmed();
            rebootRequired_ = (val == QStringLiteral("1") ||
                               val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0);
            emit stateChanged();
        }
        return;
    }

    if (line.startsWith(QStringLiteral("[DOWNLOAD_BYTES:"))) {
        const int endBracket = line.indexOf(']');
        if (endBracket > 16) {
            const QString payload = line.mid(16, endBracket - 16).trimmed();
            const QStringList parts = payload.split('/');
            if (parts.size() == 2) {
                bool okRx = false;
                bool okTot = false;
                const qint64 rx = parts[0].toLongLong(&okRx);
                const qint64 tot = parts[1].toLongLong(&okTot);
                if (okRx && okTot) {
                    if (tot > 0) {
                        estimatedSizeText_ = formatByteSize(tot);
                        downloadSizeText_ = QStringLiteral("%1 / %2")
                                                .arg(formatByteSize(rx), formatByteSize(tot));
                    } else if (rx > 0) {
                        downloadSizeText_ = QStringLiteral("%1 downloaded").arg(formatByteSize(rx));
                    } else {
                        downloadSizeText_ = QStringLiteral("0 KB");
                    }
                    emit stateChanged();
                }
            }
        }
        return;
    }

    if (line.startsWith(QStringLiteral("[STAGE:"))) {
        const int endBracket = line.indexOf(']');
        if (endBracket > 7) {
            bool ok = false;
            const int pct = line.mid(7, endBracket - 7).toInt(&ok);
            if (ok) {
                updateProgress_ = qBound(0.0, pct / 100.0, 1.0);
                if (pct < 30) {
                    phase_ = Phase::Downloading;
                } else if (pct < 45) {
                    phase_ = Phase::Verifying;
                } else if (pct < 60) {
                    phase_ = Phase::Building;
                } else if (pct < 70) {
                    phase_ = Phase::Testing;
                } else if (pct < 90) {
                    phase_ = Phase::Installing;
                } else if (pct < 95) {
                    phase_ = Phase::Verifying;
                } else if (pct < 100) {
                    phase_ = rebootRequired_ ? Phase::RestartRequired : Phase::Verifying;
                } else {
                    phase_ = rebootRequired_ ? Phase::RestartRequired : Phase::Completed;
                }
            }
            updateStageText_ = line.mid(endBracket + 1).trimmed();
            if (!updateStageText_.isEmpty()) {
                lastStageLabel_ = updateStageText_;
            }
            emit stateChanged();
        }
        return;
    }

    if (line.contains(QStringLiteral("CRITICAL: automatic rollback failed"),
                      Qt::CaseInsensitive) ||
        line.contains(QStringLiteral("CRITICAL: rollback helper is unavailable"),
                      Qt::CaseInsensitive)) {
        rollbackFailed_ = true;
        lastInstallErrorLine_ = line;
        return;
    }

    if (line.startsWith(QStringLiteral("[OS-UPDATE]"))) {
        return;
    }

    if (line.contains(QStringLiteral("error:"), Qt::CaseInsensitive) ||
        line.contains(QStringLiteral("Error:"), Qt::CaseSensitive) ||
        line.contains(QStringLiteral("fatal:"), Qt::CaseInsensitive) ||
        line.contains(QStringLiteral("CHECK failed"), Qt::CaseSensitive) ||
        line.contains(QStringLiteral("***Failed"), Qt::CaseSensitive) ||
        line.contains(QStringLiteral("***Exception"), Qt::CaseSensitive) ||
        line.contains(QStringLiteral("(SEGFAULT)"), Qt::CaseSensitive) ||
        line.contains(QStringLiteral("(Failed)"), Qt::CaseSensitive) ||
        line.contains(QStringLiteral("(Subprocess aborted)"), Qt::CaseSensitive)) {
        lastInstallErrorLine_ = line;
        return;
    }

    if (lastInstallErrorLine_.isEmpty() ||
        (!lastInstallErrorLine_.contains(QStringLiteral("error:"), Qt::CaseInsensitive) &&
         !lastInstallErrorLine_.contains(QStringLiteral("Error:"), Qt::CaseSensitive))) {
        lastInstallErrorLine_ = line;
    }
}

void UpdateChecker::handleInstallOutput() {
    if (!installProcess_) {
        return;
    }
    const QString chunk = QString::fromUtf8(installProcess_->readAllStandardOutput());
    const QStringList lines = chunk.split('\n', Qt::SkipEmptyParts);
    for (const QString& rawLine : lines) {
        processInstallLine(rawLine);
    }
}

void UpdateChecker::handleInstallFinished(int exitCode, QProcess::ExitStatus exitStatus) {
    updating_ = false;
    refreshUpdateHistory();
    if (exitStatus != QProcess::NormalExit || exitCode != 0) {
        phase_ = Phase::Failed;
        rebootRequired_ = false;
        restarting_ = false;
        updateCompleted_ = false;
        const QString stagePrefix = lastStageLabel_.isEmpty()
                                        ? QStringLiteral("Update failed")
                                        : QStringLiteral("Failed during '%1'").arg(lastStageLabel_);
        if (rollbackFailed_) {
            errorMessage_ =
                QStringLiteral("%1 (exit %2): %3. Automatic rollback failed; manual recovery may be required. Logs: %4")
                    .arg(stagePrefix)
                    .arg(exitCode)
                    .arg(lastInstallErrorLine_, logFilePath());
            updateStageText_ =
                QStringLiteral("Update and rollback failed. Manual recovery may be required.");
        } else if (lastInstallErrorLine_.isEmpty()) {
            errorMessage_ =
                QStringLiteral("%1 (exit %2). Previous OS version preserved. Logs: %3")
                    .arg(stagePrefix)
                    .arg(exitCode)
                    .arg(logFilePath());
            updateStageText_ = lastStageLabel_.isEmpty()
                                   ? QStringLiteral("Update failed. Previous OS preserved.")
                                   : QStringLiteral("Failed during %1 Previous OS preserved.")
                                         .arg(lastStageLabel_);
        } else {
            errorMessage_ = QStringLiteral("%1 (exit %2): %3 — Logs: %4")
                                .arg(stagePrefix)
                                .arg(exitCode)
                                .arg(lastInstallErrorLine_, logFilePath());
            updateStageText_ = lastStageLabel_.isEmpty()
                                   ? QStringLiteral("Update failed. Previous OS preserved.")
                                   : QStringLiteral("Failed during %1 Previous OS preserved.")
                                         .arg(lastStageLabel_);
        }
        common::Logger::error("UpdateChecker", errorMessage_.toStdString());
        emit stateChanged();
        return;
    }

    if (rebootRequired_) {
        phase_ = Phase::RestartRequired;
        updateProgress_ = 0.98;
        updateStageText_ = QStringLiteral("Restart required. Choose Restart Now when ready.");
        emit stateChanged();
        return;
    }

    phase_ = Phase::Completed;
    updateProgress_ = 1.0;
    updateStageText_ = QStringLiteral("Update completed.");
    updateAvailable_ = false;
    updateCompleted_ = true;
    emit stateChanged();
}

void UpdateChecker::triggerReboot() {
    if (restarting_) {
        return;
    }
    restarting_ = true;
    phase_ = Phase::Restarting;
    updateProgress_ = 1.0;
    updateStageText_ = QStringLiteral("Restarting system...");
    emit stateChanged();

    QString err;
    if (rebootCallback_) {
        err = rebootCallback_();
    } else if (shellController_) {
        err = shellController_->executePowerAction(QStringLiteral("reboot"));
    } else {
        err = QStringLiteral("No reboot controller available.");
    }

    if (!err.isEmpty()) {
        restarting_ = false;
        phase_ = Phase::RestartRequired;
        errorMessage_ = QStringLiteral("Unable to restart the system: %1").arg(err);
        updateStageText_ = QStringLiteral("Restart required. Please restart manually.");
        common::Logger::error("UpdateChecker", errorMessage_.toStdString());
        emit stateChanged();
    }
}

void UpdateChecker::verifyPendingUpdateOnBoot() {
    // Check if an automatic rollback occurred before/during boot
    const QString rollbackPath = QDir(stateDir_).filePath(QStringLiteral("last-rollback"));
    QFile rollbackFile(rollbackPath);
    if (rollbackFile.exists() && rollbackFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString reason;
        QString prevCommit;
        QString status;
        QTextStream rbIn(&rollbackFile);
        while (!rbIn.atEnd()) {
            const QString line = rbIn.readLine().trimmed();
            if (line.startsWith(QStringLiteral("REASON="))) reason = line.mid(7).trimmed();
            else if (line.startsWith(QStringLiteral("PREVIOUS_COMMIT="))) prevCommit = line.mid(16).trimmed();
            else if (line.startsWith(QStringLiteral("STATUS="))) status = line.mid(7).trimmed();
        }
        rollbackStatusText_ = QStringLiteral("%1 (%2) — %3")
            .arg(status.isEmpty() ? QStringLiteral("ROLLED_BACK") : status,
                 prevCommit.isEmpty() ? QStringLiteral("previous") : prevCommit.left(7),
                 reason.isEmpty() ? QStringLiteral("Recovered previous OS") : reason);
        healthStatusText_ = QStringLiteral("Recovered via Rollback");
    }

    const QString pendingPath = QDir(stateDir_).filePath(QStringLiteral("pending-verification"));
    QFile pendingFile(pendingPath);
    if (!pendingFile.exists()) {
        emit stateChanged();
        return;
    }

    if (!pendingFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return;
    }

    QString targetCommit;
    QTextStream in(&pendingFile);
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line.startsWith(QStringLiteral("TARGET_COMMIT="))) {
            targetCommit = line.mid(14).trimmed();
        }
    }
    pendingFile.close();

    if (targetCommit.isEmpty()) {
        QFile::remove(pendingPath);
        return;
    }

    // Run system health check script when installed and using default OS state directory
    const QString healthScript = QStringLiteral("/usr/local/bin/os-health-check");
    if (stateDir_ == QString::fromLatin1(kDefaultStateDir) && QFileInfo::exists(healthScript)) {
        QProcess hc;
        hc.start(healthScript);
        if (hc.waitForFinished(5000) && hc.exitCode() != 0) {
            healthStatusText_ = QStringLiteral("Health Check Failed");
            phase_ = Phase::Failed;
            errorMessage_ = QStringLiteral("Post-update health check failed (exit %1). Logs: %2")
                                .arg(hc.exitCode())
                                .arg(logFilePath());
            updateStageText_ = QStringLiteral("Post-boot health check failed.");
            emit stateChanged();
            return;
        }
    }

    QFile::remove(pendingPath);

    const bool knownInstalled = !installedCommit_.isEmpty() &&
                                installedCommit_ != QStringLiteral("unknown");
    if (knownInstalled && targetCommit.compare(installedCommit_, Qt::CaseInsensitive) == 0) {
        phase_ = Phase::Completed;
        updateCompleted_ = true;
        updateAvailable_ = false;
        rebootRequired_ = false;
        restarting_ = false;
        updateProgress_ = 1.0;
        healthStatusText_ = QStringLiteral("Healthy (Verified)");
        errorMessage_.clear();
        updateStageText_ = QStringLiteral("Update completed successfully (build %1).")
                               .arg(installedCommitShort());

        const QString completedPath = QDir(stateDir_).filePath(QStringLiteral("last-completed"));
        QFile completedFile(completedPath);
        if (completedFile.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate)) {
            QTextStream out(&completedFile);
            out << "TARGET_COMMIT=" << targetCommit << "\n";
            out << "VERIFIED_AT=" << QDateTime::currentDateTimeUtc().toString(Qt::ISODate) << "\n";
        }

        common::Logger::info("UpdateChecker",
                             "Post-boot update verification succeeded for commit " +
                             installedCommitShort().toStdString());
        emit stateChanged();
        emit updateCompletedAfterReboot();
    } else {
        phase_ = Phase::Failed;
        updateCompleted_ = false;
        errorMessage_ = QStringLiteral(
            "System restarted, but expected update (%1) is not active (running %2). Logs: %3")
                            .arg(targetCommit.left(7), installedCommitShort(), logFilePath());
        updateStageText_ = QStringLiteral("Post-boot update verification failed.");
        common::Logger::error("UpdateChecker", errorMessage_.toStdString());
        emit stateChanged();
    }
}

} // namespace os::shell
