#include "BatteryMonitor.hpp"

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

using os::shell::BatteryMonitor;

namespace {

void writeSysfsFile(const QString& dir, const QString& name, const QString& content) {
    QFile f(QDir(dir).filePath(name));
    CHECK(f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate));
    QTextStream out(&f);
    out << content;
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    // 1. Unavailable battery
    BatteryMonitor bat;
    int startedCount = 0;
    int stoppedCount = 0;
    QObject::connect(&bat, &BatteryMonitor::chargingStarted, [&startedCount]() { ++startedCount; });
    QObject::connect(&bat, &BatteryMonitor::chargingStopped, [&stoppedCount]() { ++stoppedCount; });

    bat.setSysfsRootForTesting(tempDir.path());
    CHECK(!bat.available());
    CHECK(bat.status() == QStringLiteral("Unavailable"));
    CHECK(startedCount == 0);
    CHECK(stoppedCount == 0);

    // 2. Charging battery at 57%
    const QString bat0 = QDir(tempDir.path()).filePath(QStringLiteral("BAT0"));
    CHECK(QDir().mkpath(bat0));
    writeSysfsFile(bat0, QStringLiteral("type"), QStringLiteral("Battery\n"));
    writeSysfsFile(bat0, QStringLiteral("present"), QStringLiteral("1\n"));
    writeSysfsFile(bat0, QStringLiteral("capacity"), QStringLiteral("57\n"));
    writeSysfsFile(bat0, QStringLiteral("status"), QStringLiteral("Charging\n"));
    writeSysfsFile(bat0, QStringLiteral("manufacturer"), QStringLiteral("TestCorp\n"));
    writeSysfsFile(bat0, QStringLiteral("model_name"), QStringLiteral("OS-BAT-1\n"));
    writeSysfsFile(bat0, QStringLiteral("technology"), QStringLiteral("Li-ion\n"));
    writeSysfsFile(bat0, QStringLiteral("cycle_count"), QStringLiteral("42\n"));
    writeSysfsFile(bat0, QStringLiteral("energy_full"), QStringLiteral("45000000\n"));
    writeSysfsFile(bat0, QStringLiteral("energy_full_design"), QStringLiteral("50000000\n"));
    writeSysfsFile(bat0, QStringLiteral("power_now"), QStringLiteral("15000000\n"));

    bat.refresh();
    CHECK(bat.available());
    CHECK(bat.percentage() == 57);
    CHECK(bat.charging());
    CHECK(!bat.full());
    CHECK(startedCount == 1);

    // Re-polling while still charging must NOT emit duplicate chargingStarted
    bat.refresh();
    CHECK(startedCount == 1);
    CHECK(bat.manufacturer() == QStringLiteral("TestCorp"));
    CHECK(bat.cycleCount() == 42);
    CHECK(bat.powerDrawText() == QStringLiteral("15.0 W"));

    // 3. Discharging low battery
    writeSysfsFile(bat0, QStringLiteral("capacity"), QStringLiteral("12\n"));
    writeSysfsFile(bat0, QStringLiteral("status"), QStringLiteral("Discharging\n"));
    bat.refresh();
    CHECK(bat.percentage() == 12);
    CHECK(!bat.charging());
    CHECK(!bat.full());
    CHECK(stoppedCount == 1);

    // 4. Full battery
    writeSysfsFile(bat0, QStringLiteral("capacity"), QStringLiteral("100\n"));
    writeSysfsFile(bat0, QStringLiteral("status"), QStringLiteral("Full\n"));
    bat.refresh();
    CHECK(bat.percentage() == 100);
    CHECK(bat.full());

    std::cout << "test_battery_monitor: all assertions passed\n";
    return 0;
}
