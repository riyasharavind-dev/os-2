#include "UpdateChecker.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTextStream>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::shell::UpdateChecker;

namespace {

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
        out << "[OS-UPDATE] Line 1\n[ROLLBACK] Restored previous OS snapshot\n";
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
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    testStageAndRebootParsing();
    testPostBootVerificationSuccess();
    testPostBootVerificationMismatch();
    testRebootCallbackHandling();
    testFailureStageReporting();
    testRollbackAndLogTailReporting();
    std::cout << "test_update_checker: all assertions passed\n";
    return 0;
}
