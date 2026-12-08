#include "BatteryMonitor.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <algorithm>

namespace os::shell {

namespace {

QString readSysfsString(const QString& dirPath, const QString& fileName) {
    QFile f(QDir(dirPath).filePath(fileName));
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    return QString::fromUtf8(f.readAll()).trimmed();
}

qint64 readSysfsInt64(const QString& dirPath, const QString& fileName, bool* okOut = nullptr) {
    const QString raw = readSysfsString(dirPath, fileName);
    if (raw.isEmpty()) {
        if (okOut) *okOut = false;
        return 0;
    }
    return raw.toLongLong(okOut);
}

} // namespace

BatteryMonitor::BatteryMonitor(QObject* parent)
    : QObject(parent),
      sysfsRoot_(QStringLiteral("/sys/class/power_supply")) {
    if (QDir(sysfsRoot_).exists()) {
        watcher_.addPath(sysfsRoot_);
    }
    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, [this](const QString&) {
        refresh();
    });

    pollTimer_.setInterval(5000);
    connect(&pollTimer_, &QTimer::timeout, this, &BatteryMonitor::refresh);
    pollTimer_.start();

    refresh();
}

void BatteryMonitor::setSysfsRootForTesting(const QString& rootDir) {
    pollTimer_.stop();
    available_ = false;
    charging_ = false;
    sysfsRoot_ = rootDir;
    refresh();
}

void BatteryMonitor::refresh() {
    bool nextAvailable = false;
    int nextPct = 0;
    QString nextStatus = QStringLiteral("Unavailable");
    bool nextCharging = false;
    bool nextFull = false;
    QString nextMfg;
    QString nextModel;
    QString nextTech;
    QString nextHealth;
    QString nextPower;
    int nextCycles = -1;

    QDir root(sysfsRoot_);
    if (root.exists()) {
        const QStringList entries = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        for (const QString& name : entries) {
            const QString devDir = root.filePath(name);
            if (readSysfsString(devDir, QStringLiteral("type")) != QStringLiteral("Battery")) {
                continue;
            }
            const QString present = readSysfsString(devDir, QStringLiteral("present"));
            if (present == QStringLiteral("0")) {
                continue;
            }

            bool capOk = false;
            int cap = static_cast<int>(readSysfsInt64(devDir, QStringLiteral("capacity"), &capOk));
            if (!capOk) {
                bool nowOk = false, fullOk = false;
                const qint64 enNow = readSysfsInt64(devDir, QStringLiteral("energy_now"), &nowOk);
                const qint64 enFull = readSysfsInt64(devDir, QStringLiteral("energy_full"), &fullOk);
                if (nowOk && fullOk && enFull > 0) {
                    cap = static_cast<int>((enNow * 100) / enFull);
                    capOk = true;
                }
            }
            if (!capOk) {
                continue;
            }

            nextAvailable = true;
            nextPct = std::clamp(cap, 0, 100);
            nextStatus = readSysfsString(devDir, QStringLiteral("status"));
            if (nextStatus.isEmpty()) {
                nextStatus = QStringLiteral("Unknown");
            }
            nextCharging = (nextStatus.compare(QStringLiteral("Charging"), Qt::CaseInsensitive) == 0);
            nextFull = (nextStatus.compare(QStringLiteral("Full"), Qt::CaseInsensitive) == 0) || nextPct == 100;

            nextMfg = readSysfsString(devDir, QStringLiteral("manufacturer"));
            nextModel = readSysfsString(devDir, QStringLiteral("model_name"));
            nextTech = readSysfsString(devDir, QStringLiteral("technology"));

            bool cycOk = false;
            const int cyc = static_cast<int>(readSysfsInt64(devDir, QStringLiteral("cycle_count"), &cycOk));
            if (cycOk && cyc >= 0) {
                nextCycles = cyc;
            }

            bool fullOk = false, designOk = false;
            const qint64 enFull = readSysfsInt64(devDir, QStringLiteral("energy_full"), &fullOk);
            const qint64 enDesign = readSysfsInt64(devDir, QStringLiteral("energy_full_design"), &designOk);
            if (fullOk && designOk && enDesign > 0) {
                const int healthPct = std::clamp(static_cast<int>((enFull * 100) / enDesign), 0, 100);
                nextHealth = QStringLiteral("%1% (%2 / %3 Wh)")
                                 .arg(healthPct)
                                 .arg(enFull / 1000000.0, 0, 'f', 1)
                                 .arg(enDesign / 1000000.0, 0, 'f', 1);
            }

            bool pwrOk = false;
            const qint64 pwrUw = readSysfsInt64(devDir, QStringLiteral("power_now"), &pwrOk);
            if (pwrOk && pwrUw > 0) {
                nextPower = QStringLiteral("%1 W").arg(pwrUw / 1000000.0, 0, 'f', 1);
            }
            break;
        }
    }

    const bool changed = (available_ != nextAvailable) || (percentage_ != nextPct) ||
                         (status_ != nextStatus) || (charging_ != nextCharging) ||
                         (full_ != nextFull) || (manufacturer_ != nextMfg) ||
                         (modelName_ != nextModel) || (technology_ != nextTech) ||
                         (healthSummary_ != nextHealth) || (powerDrawText_ != nextPower) ||
                         (cycleCount_ != nextCycles);

    const bool prevCharging = charging_;
    const bool prevAvailable = available_;

    available_ = nextAvailable;
    percentage_ = nextPct;
    status_ = nextStatus;
    charging_ = nextCharging;
    full_ = nextFull;
    manufacturer_ = nextMfg;
    modelName_ = nextModel;
    technology_ = nextTech;
    healthSummary_ = nextHealth;
    powerDrawText_ = nextPower;
    cycleCount_ = nextCycles;

    if (changed) {
        emit batteryChanged();
    }
    if (nextAvailable && nextCharging && (!prevAvailable || !prevCharging)) {
        emit chargingStarted();
    } else if (prevCharging && (!nextAvailable || !nextCharging)) {
        emit chargingStopped();
    }
}

} // namespace os::shell
