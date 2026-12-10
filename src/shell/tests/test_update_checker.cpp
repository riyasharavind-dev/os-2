#include "UpdateChecker.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QEventLoop>
#include <QHostAddress>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>
#include <QTemporaryDir>
#include <QTextStream>

#include <cstdlib>
#include <iostream>
#include <utility>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::shell::UpdateChecker;

namespace {

class HttpFixture {
public:
    HttpFixture(QByteArray body, bool closeWithoutResponse = false)
        : body_(std::move(body)), closeWithoutResponse_(closeWithoutResponse) {
        QObject::connect(&server_, &QTcpServer::newConnection, [&]() {
            while (server_.hasPendingConnections()) {
                QTcpSocket* socket = server_.nextPendingConnection();
                if (closeWithoutResponse_) {
                    socket->abort();
                    socket->deleteLater();
                    continue;
                }

                const QByteArray response =
                    QByteArrayLiteral("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n") +
                    QByteArrayLiteral("Content-Length: ") + QByteArray::number(body_.size()) +
                    QByteArrayLiteral("\r\nConnection: close\r\n\r\n") + body_;
                socket->write(response);
                socket->disconnectFromHost();
                QObject::connect(socket, &QTcpSocket::disconnected,
                                 socket, &QObject::deleteLater);
            }
        });
    }

    bool start() {
        return server_.listen(QHostAddress::LocalHost, 0);
    }

    QUrl url() const {
        return QUrl(QStringLiteral("http://127.0.0.1:%1/commits/main")
                        .arg(server_.serverPort()));
    }

private:
    QTcpServer server_;
    QByteArray body_;
    bool closeWithoutResponse_ = false;
};

bool waitForCheck(UpdateChecker& checker) {
    QEventLoop loop;
    QTimer timeout;
    timeout.setSingleShot(true);
    QObject::connect(&timeout, &QTimer::timeout, &loop, &QEventLoop::quit);
    QObject::connect(&checker, &UpdateChecker::stateChanged, &loop, [&]() {
        if (!checker.checking()) {
            loop.quit();
        }
    });

    timeout.start(5000);
    checker.checkForUpdates();
    if (checker.checking()) {
        loop.exec();
    }
    return !checker.checking();
}

void testStageAndRebootParsing() {
    UpdateChecker checker(false);
    checker.processInstallLine(QStringLiteral("[STAGE:20] Downloading update..."));
    CHECK(checker.phase() == UpdateChecker::Phase::Downloading);
    CHECK(checker.statusText() == QStringLiteral("Downloading update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:30] Verifying source and commit..."));
    CHECK(checker.phase() == UpdateChecker::Phase::Verifying);
    CHECK(checker.statusText() == QStringLiteral("Verifying update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:45] Configuring and building OS components..."));
    CHECK(checker.phase() == UpdateChecker::Phase::Building);
    CHECK(checker.statusText() == QStringLiteral("Building update..."));

    checker.processInstallLine(QStringLiteral("[DOWNLOAD_BYTES:5242880/10485760]"));
    CHECK(checker.estimatedSizeText() == QStringLiteral("10.0 MB"));
    CHECK(checker.downloadSizeText() == QStringLiteral("5.0 MB / 10.0 MB"));

    checker.processInstallLine(QStringLiteral("[STAGE:60] Running all automated tests..."));
    CHECK(checker.phase() == UpdateChecker::Phase::Testing);
    CHECK(checker.statusText() == QStringLiteral("Testing update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:80] Installing verified update..."));
    CHECK(checker.phase() == UpdateChecker::Phase::Installing);
    CHECK(checker.statusText() == QStringLiteral("Installing update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:90] Verifying installed components and services..."));
    CHECK(checker.phase() == UpdateChecker::Phase::Verifying);

    checker.processInstallLine(QStringLiteral("[REBOOT_REQUIRED:1]"));
    CHECK(checker.rebootRequired());

    checker.processInstallLine(QStringLiteral("[STAGE:95] Restart required. Ready to reboot."));
    CHECK(checker.phase() == UpdateChecker::Phase::RestartRequired);
    CHECK(checker.statusText() == QStringLiteral("Restart required"));
}

void testUpdateDetectionAndDuplicateNotificationGuard() {
    const QByteArray sha = QByteArrayLiteral("abcdef1234567890abcdef1234567890abcdef12");
    const QByteArray payload =
        QByteArrayLiteral("{\"sha\":\"") + sha +
        QByteArrayLiteral("\",\"commit\":{\"message\":\"Fix update notice\","
                          "\"committer\":{\"date\":\"2026-03-01T10:00:00Z\"},"
                          "\"author\":{\"name\":\"OS Maintainer\"}}}");
    HttpFixture fixture(payload);
    CHECK(fixture.start());

    UpdateChecker checker(false);
    checker.setApiUrlForTesting(fixture.url());
    checker.setInstalledCommitForTesting(QStringLiteral("1111111111111111111111111111111111111111"));

    int notificationCount = 0;
    QString notifiedCommit;
    QString notifiedMessage;
    QObject::connect(&checker, &UpdateChecker::newUpdateDetected,
                     [&](const QString& commit, const QString& message) {
        ++notificationCount;
        notifiedCommit = commit;
        notifiedMessage = message;
    });

    CHECK(waitForCheck(checker));
    CHECK(checker.updateAvailable());
    CHECK(checker.latestCommitShort() == QStringLiteral("abcdef1"));
    CHECK(notificationCount == 1);
    CHECK(notifiedCommit == QStringLiteral("abcdef1"));
    CHECK(notifiedMessage == QStringLiteral("Fix update notice"));

    CHECK(waitForCheck(checker));
    CHECK(notificationCount == 1);
}

void testCurrentVersionDoesNotNotify() {
    const QByteArray sha = QByteArrayLiteral("abcdef1234567890abcdef1234567890abcdef12");
    HttpFixture fixture(QByteArrayLiteral("{\"sha\":\"") + sha +
                        QByteArrayLiteral("\",\"commit\":{\"message\":\"Already installed\"}}"));
    CHECK(fixture.start());

    UpdateChecker checker(false);
    checker.setApiUrlForTesting(fixture.url());
    checker.setInstalledCommitForTesting(QString::fromLatin1(sha));

    int notificationCount = 0;
    QObject::connect(&checker, &UpdateChecker::newUpdateDetected,
                     [&notificationCount](const QString&, const QString&) {
        ++notificationCount;
    });

    CHECK(waitForCheck(checker));
    CHECK(!checker.updateAvailable());
    CHECK(notificationCount == 0);
}

void testFailedGitFallbackReportsErrorAndClearsChecking() {
    HttpFixture fixture({}, true);
    CHECK(fixture.start());

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    UpdateChecker checker(false);
    checker.setApiUrlForTesting(fixture.url());
    checker.setGitExecutableForTesting(tempDir.filePath(QStringLiteral("missing-git")));
    CHECK(waitForCheck(checker));
    CHECK(!checker.checking());
    CHECK(checker.errorMessage().contains(QStringLiteral("fallback could not start")));
}

void testPostBootVerificationSuccess() {
    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    const QString pendingPath = QDir(tempDir.path()).filePath(QStringLiteral("pending-verification"));
    {
        QFile f(pendingPath);
        CHECK(f.open(QIODevice::WriteOnly | QIODevice::Text));
        QTextStream out(&f);
        out << "TARGET_COMMIT=abcdef1234567890\n";
        out << "REBOOT_REQUIRED=1\n";
    }

    UpdateChecker checker(false);
    checker.setStateDir(tempDir.path());
    checker.setInstalledCommitForTesting(QStringLiteral("abcdef1234567890"));

    bool notified = false;
    QObject::connect(&checker, &UpdateChecker::updateCompletedAfterReboot,
                     [&notified]() { notified = true; });

    checker.verifyPendingUpdateOnBoot();

    CHECK(notified);
    CHECK(checker.phase() == UpdateChecker::Phase::Completed);
    CHECK(checker.updateCompleted());
    CHECK(checker.errorMessage().isEmpty());
    CHECK(!QFile::exists(pendingPath));
    CHECK(QFile::exists(QDir(tempDir.path()).filePath(QStringLiteral("last-completed"))));
}

void testPostBootVerificationMismatch() {
    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    const QString pendingPath = QDir(tempDir.path()).filePath(QStringLiteral("pending-verification"));
    {
        QFile f(pendingPath);
        CHECK(f.open(QIODevice::WriteOnly | QIODevice::Text));
        QTextStream out(&f);
        out << "TARGET_COMMIT=9999999999999999\n";
        out << "REBOOT_REQUIRED=1\n";
    }

    UpdateChecker checker(false);
    checker.setStateDir(tempDir.path());
    checker.setInstalledCommitForTesting(QStringLiteral("1111111111111111"));

    bool notified = false;
    QObject::connect(&checker, &UpdateChecker::updateCompletedAfterReboot,
                     [&notified]() { notified = true; });

    checker.verifyPendingUpdateOnBoot();

    CHECK(!notified);
    CHECK(checker.phase() == UpdateChecker::Phase::Failed);
    CHECK(!checker.updateCompleted());
    CHECK(!checker.errorMessage().isEmpty());
    CHECK(!QFile::exists(pendingPath));
}

void testRebootCallbackHandling() {
    UpdateChecker checker(false);
    bool rebootCalled = false;
    checker.setRebootCallback([&rebootCalled]() -> QString {
        rebootCalled = true;
        return {};
    });

    checker.triggerReboot();
    CHECK(rebootCalled);
    CHECK(checker.restarting());
    CHECK(checker.phase() == UpdateChecker::Phase::Restarting);

    UpdateChecker failingChecker(false);
    failingChecker.setRebootCallback([]() -> QString {
        return QStringLiteral("Permission denied");
    });
    failingChecker.triggerReboot();
    CHECK(!failingChecker.restarting());
    CHECK(failingChecker.phase() == UpdateChecker::Phase::RestartRequired);
    CHECK(failingChecker.errorMessage().contains(QStringLiteral("Permission denied")));
}

void testUpdateDoesNotRestartAutomatically() {
    UpdateChecker checker(false);
    bool rebootRequested = false;
    QObject::connect(&checker, &UpdateChecker::rebootRequested,
                     [&rebootRequested]() { rebootRequested = true; });

    checker.processInstallLine(QStringLiteral("[REBOOT_REQUIRED:1]"));
    checker.handleInstallFinished(0, QProcess::NormalExit);

    CHECK(checker.rebootRequired());
    CHECK(!checker.restarting());
    CHECK(checker.phase() == UpdateChecker::Phase::RestartRequired);
    CHECK(checker.updateStageText().contains(QStringLiteral("Choose Restart Now")));
    CHECK(!rebootRequested);
}

void testFailureStageReporting() {
    UpdateChecker checker(false);
    checker.processInstallLine(QStringLiteral("[DOWNLOAD_BYTES:5242880/10485760]"));
    CHECK(checker.estimatedSizeText() == QStringLiteral("10.0 MB"));
    CHECK(checker.downloadSizeText() == QStringLiteral("5.0 MB / 10.0 MB"));

    checker.processInstallLine(QStringLiteral("[STAGE:60] Running all automated tests..."));
    checker.processInstallLine(QStringLiteral("CHECK failed at test_browser_and_index.cpp:138"));
    checker.handleInstallFinished(8, QProcess::NormalExit);
    CHECK(checker.phase() == UpdateChecker::Phase::Failed);
    CHECK(checker.errorMessage().contains(QStringLiteral("Running all automated tests...")));
    CHECK(checker.errorMessage().contains(QStringLiteral("exit 8")));
    CHECK(checker.errorMessage().contains(QStringLiteral("CHECK failed")));
    CHECK(checker.updateStageText().contains(QStringLiteral("Previous OS preserved")));

    UpdateChecker rollbackFailure(false);
    rollbackFailure.processInstallLine(
        QStringLiteral("[OS-UPDATE] CRITICAL: automatic rollback failed (exit 31)."));
    rollbackFailure.handleInstallFinished(1, QProcess::NormalExit);
    CHECK(rollbackFailure.phase() == UpdateChecker::Phase::Failed);
    CHECK(rollbackFailure.errorMessage().contains(QStringLiteral("rollback failed")));
    CHECK(rollbackFailure.updateStageText().contains(QStringLiteral("Manual recovery")));
}

void testRollbackAndLogTailReporting() {
    QTemporaryDir tmpDir;
    CHECK(tmpDir.isValid());

    {
        QFile rb(tmpDir.filePath(QStringLiteral("last-rollback")));
        CHECK(rb.open(QIODevice::WriteOnly | QIODevice::Text));
        QTextStream out(&rb);
        out << "STATUS=ROLLED_BACK\n"
            << "REASON=Health check failed\n"
            << "PREVIOUS_COMMIT=1111111aaaaaaa\n";
    }
    const QString logPath = tmpDir.filePath(QStringLiteral("os-update.log"));
    {
        QFile lf(logPath);
        CHECK(lf.open(QIODevice::WriteOnly | QIODevice::Text));
        QTextStream out(&lf);
        out << "[OS-UPDATE] Target commit: abcdef1234567890\n"
            << "[ROLLBACK] Restored previous OS snapshot\n";
    }

    UpdateChecker checker(false);
    checker.setStateDir(tmpDir.path());
    checker.setLogFileForTesting(logPath);
    checker.verifyPendingUpdateOnBoot();
    CHECK(checker.rollbackStatusText().contains(QStringLiteral("ROLLED_BACK")));
    CHECK(checker.rollbackStatusText().contains(QStringLiteral("1111111")));
    CHECK(checker.healthStatusText() == QStringLiteral("Recovered via Rollback"));

    checker.refreshLogTail();
    CHECK(checker.logTailText().contains(QStringLiteral("Restored previous OS snapshot")));
    CHECK(checker.updateHistoryText().contains(QStringLiteral("[ROLLBACK]")));
    CHECK(checker.updateHistoryText().contains(QStringLiteral("abcdef1234567890")));
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    testUpdateDetectionAndDuplicateNotificationGuard();
    testCurrentVersionDoesNotNotify();
    testFailedGitFallbackReportsErrorAndClearsChecking();
    testStageAndRebootParsing();
    testPostBootVerificationSuccess();
    testPostBootVerificationMismatch();
    testRebootCallbackHandling();
    testUpdateDoesNotRestartAutomatically();
    testFailureStageReporting();
    testRollbackAndLogTailReporting();
    std::cout << "test_update_checker: all assertions passed\n";
    return 0;
}
