#include "BatteryMonitor.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTextStream>

#include <cassert>
#include <iostream>

using os::shell::BatteryMonitor;

namespace {

void writeSysfsFile(const QString& dir, const QString& name, const QString& content) {
    QFile f(QDir(dir).filePath(name));
    assert(f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate));
    QTextStream out(&f);
    out << content;
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    // 1. Unavailable battery
    BatteryMonitor bat;
    bat.setSysfsRootForTesting(tempDir.path());
    assert(!bat.available());
    assert(bat.status() == QStringLiteral("Unavailable"));

    // 2. Charging battery at 57%
    const QString bat0 = QDir(tempDir.path()).filePath(QStringLiteral("BAT0"));
    assert(QDir().mkpath(bat0));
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
    assert(bat.available());
    assert(bat.percentage() == 57);
    assert(bat.charging());
    assert(!bat.full());
    assert(bat.manufacturer() == QStringLiteral("TestCorp"));
    assert(bat.cycleCount() == 42);
    assert(bat.powerDrawText() == QStringLiteral("15.0 W"));

    // 3. Discharging low battery
    writeSysfsFile(bat0, QStringLiteral("capacity"), QStringLiteral("12\n"));
    writeSysfsFile(bat0, QStringLiteral("status"), QStringLiteral("Discharging\n"));
    bat.refresh();
    assert(bat.percentage() == 12);
    assert(!bat.charging());
    assert(!bat.full());

    // 4. Full battery
    writeSysfsFile(bat0, QStringLiteral("capacity"), QStringLiteral("100\n"));
    writeSysfsFile(bat0, QStringLiteral("status"), QStringLiteral("Full\n"));
    bat.refresh();
    assert(bat.percentage() == 100);
    assert(bat.full());

    std::cout << "test_battery_monitor: all assertions passed\n";
    return 0;
}
