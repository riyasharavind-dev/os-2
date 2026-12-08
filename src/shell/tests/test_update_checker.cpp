#include "UpdateChecker.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTextStream>

#include <cassert>
#include <iostream>

using os::shell::UpdateChecker;

namespace {

void testStageAndRebootParsing() {
    UpdateChecker checker(false);
    checker.processInstallLine(QStringLiteral("[STAGE:20] Downloading update..."));
    assert(checker.phase() == UpdateChecker::Phase::Downloading);
    assert(checker.statusText() == QStringLiteral("Downloading update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:30] Verifying source and commit..."));
    assert(checker.phase() == UpdateChecker::Phase::Verifying);
    assert(checker.statusText() == QStringLiteral("Verifying update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:45] Configuring and building OS components..."));
    assert(checker.phase() == UpdateChecker::Phase::Building);
    assert(checker.statusText() == QStringLiteral("Building update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:60] Running all automated tests..."));
    assert(checker.phase() == UpdateChecker::Phase::Testing);
    assert(checker.statusText() == QStringLiteral("Testing update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:80] Installing verified update..."));
    assert(checker.phase() == UpdateChecker::Phase::Installing);
    assert(checker.statusText() == QStringLiteral("Installing update..."));

    checker.processInstallLine(QStringLiteral("[STAGE:90] Verifying installed components and services..."));
    assert(checker.phase() == UpdateChecker::Phase::Verifying);

    checker.processInstallLine(QStringLiteral("[REBOOT_REQUIRED:1]"));
    assert(checker.rebootRequired());

    checker.processInstallLine(QStringLiteral("[STAGE:95] Restart required. Ready to reboot."));
    assert(checker.phase() == UpdateChecker::Phase::RestartRequired);
    assert(checker.statusText() == QStringLiteral("Restart required"));
}

void testPostBootVerificationSuccess() {
    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    const QString pendingPath = QDir(tempDir.path()).filePath(QStringLiteral("pending-verification"));
    {
        QFile f(pendingPath);
        assert(f.open(QIODevice::WriteOnly | QIODevice::Text));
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

    assert(notified);
    assert(checker.phase() == UpdateChecker::Phase::Completed);
    assert(checker.updateCompleted());
    assert(checker.errorMessage().isEmpty());
    assert(!QFile::exists(pendingPath));
    assert(QFile::exists(QDir(tempDir.path()).filePath(QStringLiteral("last-completed"))));
}

void testPostBootVerificationMismatch() {
    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    const QString pendingPath = QDir(tempDir.path()).filePath(QStringLiteral("pending-verification"));
    {
        QFile f(pendingPath);
        assert(f.open(QIODevice::WriteOnly | QIODevice::Text));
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

    assert(!notified);
    assert(checker.phase() == UpdateChecker::Phase::Failed);
    assert(!checker.updateCompleted());
    assert(!checker.errorMessage().isEmpty());
    assert(!QFile::exists(pendingPath));
}

void testRebootCallbackHandling() {
    UpdateChecker checker(false);
    bool rebootCalled = false;
    checker.setRebootCallback([&rebootCalled]() -> QString {
        rebootCalled = true;
        return {};
    });

    checker.triggerReboot();
    assert(rebootCalled);
    assert(checker.restarting());
    assert(checker.phase() == UpdateChecker::Phase::Restarting);

    UpdateChecker failingChecker(false);
    failingChecker.setRebootCallback([]() -> QString {
        return QStringLiteral("Permission denied");
    });
    failingChecker.triggerReboot();
    assert(!failingChecker.restarting());
    assert(failingChecker.phase() == UpdateChecker::Phase::RestartRequired);
    assert(failingChecker.errorMessage().contains(QStringLiteral("Permission denied")));
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    testStageAndRebootParsing();
    testPostBootVerificationSuccess();
    testPostBootVerificationMismatch();
    testRebootCallbackHandling();
    std::cout << "test_update_checker: all assertions passed\n";
    return 0;
}
