#include "SystemMetricsProvider.hpp"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QHostAddress>
#include <QNetworkInterface>
#include <QRegularExpression>
#include <QStorageInfo>
#include <QSysInfo>
#include <QTextStream>
#include <QThread>

#ifdef Q_OS_LINUX
#include <pwd.h>
#include <unistd.h>
#endif

namespace os::sysmon {

namespace {

QString readTextFile(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    return QString::fromUtf8(file.readAll());
}

QString readTrimmedFile(const QString& path) {
    return readTextFile(path).trimmed();
}

} // namespace

SystemMetricsProvider::SystemMetricsProvider() {
    loadStaticCpuInfo();
}

void SystemMetricsProvider::loadStaticCpuInfo() {
    logicalCores_ = qMax(1, QThread::idealThreadCount());
    const QString cpuinfo = readTextFile(QStringLiteral("/proc/cpuinfo"));
    if (!cpuinfo.isEmpty()) {
        int countedCores = 0;
        const QStringList lines = cpuinfo.split(QLatin1Char('\n'));
        for (const QString& line : lines) {
            if (line.startsWith(QStringLiteral("processor"))) {
                ++countedCores;
            } else if (cpuModel_.isEmpty() &&
                       (line.startsWith(QStringLiteral("model name")) ||
                        line.startsWith(QStringLiteral("Hardware")) ||
                        line.startsWith(QStringLiteral("Processor")))) {
                const int colon = line.indexOf(QLatin1Char(':'));
                if (colon >= 0) {
                    cpuModel_ = line.mid(colon + 1).trimmed();
                }
            }
        }
        if (countedCores > 0) {
            logicalCores_ = countedCores;
        }
    }
    if (cpuModel_.isEmpty()) {
        cpuModel_ = QSysInfo::currentCpuArchitecture() + QStringLiteral(" Processor");
    }
}

bool SystemMetricsProvider::parseProcStat(const QString& content,
                                          CpuStatSnapshot& aggregate,
                                          QVector<CpuStatSnapshot>& perCore) {
    perCore.clear();
    bool foundAggregate = false;
    const QStringList lines = content.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString& line : lines) {
        if (!line.startsWith(QStringLiteral("cpu"))) {
            continue;
        }
        const QStringList parts = line.split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        if (parts.size() < 5) {
            continue;
        }
        CpuStatSnapshot snap;
        snap.user = parts.value(1).toULongLong();
        snap.nice = parts.value(2).toULongLong();
        snap.system = parts.value(3).toULongLong();
        snap.idle = parts.value(4).toULongLong();
        snap.iowait = parts.value(5).toULongLong();
        snap.irq = parts.value(6).toULongLong();
        snap.softirq = parts.value(7).toULongLong();
        snap.steal = parts.value(8).toULongLong();

        if (parts.at(0) == QStringLiteral("cpu")) {
            aggregate = snap;
            foundAggregate = true;
        } else if (parts.at(0).startsWith(QStringLiteral("cpu"))) {
            perCore.append(snap);
        }
    }
    return foundAggregate;
}

MemoryInfoSnapshot SystemMetricsProvider::parseProcMeminfo(const QString& content) {
    MemoryInfoSnapshot out;
    if (content.isEmpty()) {
        return out;
    }

    QMap<QString, uint64_t> kb;
    const QStringList lines = content.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString& line : lines) {
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon <= 0) {
            continue;
        }
        const QString key = line.left(colon).trimmed();
        const QStringList vals = line.mid(colon + 1).trimmed().split(QRegularExpression(QStringLiteral("\\s+")));
        if (!vals.isEmpty()) {
            bool ok = false;
            const uint64_t val = vals.at(0).toULongLong(&ok);
            if (ok) {
                kb.insert(key, val);
            }
        }
    }

    if (!kb.contains(QStringLiteral("MemTotal"))) {
        return out;
    }

    out.valid = true;
    out.totalBytes = kb.value(QStringLiteral("MemTotal")) * 1024ULL;
    out.freeBytes = kb.value(QStringLiteral("MemFree")) * 1024ULL;
    out.buffersBytes = kb.value(QStringLiteral("Buffers")) * 1024ULL;
    out.cachedBytes = kb.value(QStringLiteral("Cached")) * 1024ULL;
    out.reclaimableBytes = kb.value(QStringLiteral("SReclaimable")) * 1024ULL;
    out.cacheTotalBytes = out.buffersBytes + out.cachedBytes + out.reclaimableBytes;

    if (kb.contains(QStringLiteral("MemAvailable"))) {
        out.availableBytes = kb.value(QStringLiteral("MemAvailable")) * 1024ULL;
    } else {
        out.availableBytes = qMin(out.totalBytes, out.freeBytes + out.cacheTotalBytes);
    }

    out.usedBytes = (out.totalBytes > out.availableBytes) ? (out.totalBytes - out.availableBytes) : 0ULL;
    out.swapTotalBytes = kb.value(QStringLiteral("SwapTotal")) * 1024ULL;
    out.swapFreeBytes = kb.value(QStringLiteral("SwapFree")) * 1024ULL;
    out.swapUsedBytes = (out.swapTotalBytes > out.swapFreeBytes) ? (out.swapTotalBytes - out.swapFreeBytes) : 0ULL;
    return out;
}

bool SystemMetricsProvider::parseProcLoadAvg(const QString& content,
                                             double& load1, double& load5, double& load15) {
    const QStringList parts = content.trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    if (parts.size() < 3) {
        return false;
    }
    bool ok1 = false, ok5 = false, ok15 = false;
    load1 = parts.at(0).toDouble(&ok1);
    load5 = parts.at(1).toDouble(&ok5);
    load15 = parts.at(2).toDouble(&ok15);
    return ok1 && ok5 && ok15;
}

DiskIoCounters SystemMetricsProvider::parseProcDiskstats(const QString& content) {
    DiskIoCounters totals;
    const QRegularExpression wholeDiskRe(QStringLiteral("^(sd[a-z]+|vd[a-z]+|hd[a-z]+|nvme\\d+n\\d+|mmcblk\\d+)$"));
    const QStringList lines = content.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString& line : lines) {
        const QStringList parts = line.trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        if (parts.size() < 10) {
            continue;
        }
        const QString devName = parts.at(2);
        if (!wholeDiskRe.match(devName).hasMatch()) {
            continue;
        }
        totals.sectorsRead += parts.at(5).toULongLong();
        totals.sectorsWritten += parts.at(9).toULongLong();
    }
    return totals;
}

QMap<QString, NetIoCounters> SystemMetricsProvider::parseProcNetDev(const QString& content) {
    QMap<QString, NetIoCounters> result;
    const QStringList lines = content.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString& line : lines) {
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon <= 0) {
            continue;
        }
        const QString iface = line.left(colon).trimmed();
        const QStringList parts = line.mid(colon + 1).trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        if (parts.size() < 9) {
            continue;
        }
        NetIoCounters counters;
        counters.rxBytes = parts.at(0).toULongLong();
        counters.txBytes = parts.at(8).toULongLong();
        result.insert(iface, counters);
    }
    return result;
}

QMap<QString, QString> SystemMetricsProvider::parseOsRelease(const QString& content) {
    QMap<QString, QString> out;
    const QStringList lines = content.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString& line : lines) {
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq <= 0) {
            continue;
        }
        const QString key = line.left(eq).trimmed();
        QString val = line.mid(eq + 1).trimmed();
        if (val.size() >= 2 && val.startsWith(QLatin1Char('"')) && val.endsWith(QLatin1Char('"'))) {
            val = val.mid(1, val.size() - 2);
        }
        out.insert(key, val);
    }
    return out;
}

QString SystemMetricsProvider::formatBytes(uint64_t bytes) {
    const double kb = 1024.0;
    const double mb = kb * 1024.0;
    const double gb = mb * 1024.0;
    const double tb = gb * 1024.0;
    if (bytes >= static_cast<uint64_t>(tb)) {
        return QString::number(bytes / tb, 'f', 2) + QStringLiteral(" TB");
    }
    if (bytes >= static_cast<uint64_t>(gb)) {
        return QString::number(bytes / gb, 'f', 2) + QStringLiteral(" GB");
    }
    if (bytes >= static_cast<uint64_t>(mb)) {
        return QString::number(bytes / mb, 'f', 1) + QStringLiteral(" MB");
    }
    if (bytes >= static_cast<uint64_t>(kb)) {
        return QString::number(bytes / kb, 'f', 1) + QStringLiteral(" KB");
    }
    return QString::number(bytes) + QStringLiteral(" B");
}

QString SystemMetricsProvider::formatRateBytesPerSec(double bytesPerSec) {
    if (bytesPerSec < 0.0) {
        bytesPerSec = 0.0;
    }
    if (bytesPerSec >= 1024.0 * 1024.0) {
        return QString::number(bytesPerSec / (1024.0 * 1024.0), 'f', 2) + QStringLiteral(" MB/s");
    }
    if (bytesPerSec >= 1024.0) {
        return QString::number(bytesPerSec / 1024.0, 'f', 1) + QStringLiteral(" KB/s");
    }
    return QString::number(bytesPerSec, 'f', 0) + QStringLiteral(" B/s");
}

QString SystemMetricsProvider::formatUptime(uint64_t seconds) {
    const uint64_t days = seconds / 86400ULL;
    const uint64_t hours = (seconds % 86400ULL) / 3600ULL;
    const uint64_t mins = (seconds % 3600ULL) / 60ULL;
    const uint64_t secs = seconds % 60ULL;
    if (days > 0) {
        return QStringLiteral("%1d %2h %3m").arg(days).arg(hours).arg(mins);
    }
    if (hours > 0) {
        return QStringLiteral("%1h %2m %3s").arg(hours).arg(mins).arg(secs);
    }
    return QStringLiteral("%1m %2s").arg(mins).arg(secs);
}

QVariantMap SystemMetricsProvider::collectCpu(bool lightweightMode) {
    QVariantMap cpu;
    cpu.insert(QStringLiteral("model"), cpuModel_);
    cpu.insert(QStringLiteral("logicalCores"), logicalCores_);

    CpuStatSnapshot agg;
    QVector<CpuStatSnapshot> cores;
    double usagePercent = 0.0;
    bool usageAvailable = false;
    QVariantList perCoreList;

    const QString statText = readTextFile(QStringLiteral("/proc/stat"));
    if (parseProcStat(statText, agg, cores)) {
        if (hasPrevCpu_) {
            const uint64_t totalDelta = agg.total() - prevAggregate_.total();
            const uint64_t busyDelta = agg.busy() - prevAggregate_.busy();
            if (totalDelta > 0) {
                usagePercent = qBound(0.0, (static_cast<double>(busyDelta) * 100.0) / static_cast<double>(totalDelta), 100.0);
                usageAvailable = true;
            }
            const int coreCount = qMin(cores.size(), prevPerCore_.size());
            for (int i = 0; i < coreCount; ++i) {
                const uint64_t ct = cores.at(i).total() - prevPerCore_.at(i).total();
                const uint64_t cb = cores.at(i).busy() - prevPerCore_.at(i).busy();
                const double pct = (ct > 0)
                    ? qBound(0.0, (static_cast<double>(cb) * 100.0) / static_cast<double>(ct), 100.0)
                    : 0.0;
                perCoreList.append(QVariantMap{
                    {QStringLiteral("core"), i},
                    {QStringLiteral("usagePercent"), qRound(pct * 10.0) / 10.0}
                });
            }
        } else {
            for (int i = 0; i < cores.size(); ++i) {
                perCoreList.append(QVariantMap{
                    {QStringLiteral("core"), i},
                    {QStringLiteral("usagePercent"), 0.0}
                });
            }
        }
        prevAggregate_ = agg;
        prevPerCore_ = cores;
        hasPrevCpu_ = true;
    }

    cpu.insert(QStringLiteral("usageAvailable"), usageAvailable);
    cpu.insert(QStringLiteral("usagePercent"), qRound(usagePercent * 10.0) / 10.0);
    cpu.insert(QStringLiteral("perCore"), perCoreList);

    // Frequency (sysfs scaling_cur_freq -> /proc/cpuinfo cpu MHz fallback)
    bool freqAvailable = false;
    double freqMhz = 0.0;
    const QString scalingFreq = readTrimmedFile(QStringLiteral("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"));
    if (!scalingFreq.isEmpty()) {
        bool ok = false;
        const double khz = scalingFreq.toDouble(&ok);
        if (ok && khz > 0.0) {
            freqMhz = khz / 1000.0;
            freqAvailable = true;
        }
    }
    if (!freqAvailable && !lightweightMode) {
        const QString cpuinfo = readTextFile(QStringLiteral("/proc/cpuinfo"));
        for (const QString& line : cpuinfo.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("cpu MHz"))) {
                const int colon = line.indexOf(QLatin1Char(':'));
                if (colon >= 0) {
                    bool ok = false;
                    const double mhz = line.mid(colon + 1).trimmed().toDouble(&ok);
                    if (ok && mhz > 0.0) {
                        freqMhz = mhz;
                        freqAvailable = true;
                        break;
                    }
                }
            }
        }
    }
    cpu.insert(QStringLiteral("frequencyAvailable"), freqAvailable);
    cpu.insert(QStringLiteral("frequencyText"),
               freqAvailable ? (QString::number(freqMhz, 'f', 0) + QStringLiteral(" MHz")) : QStringLiteral("Unavailable"));

    // Load average
    double l1 = 0.0, l5 = 0.0, l15 = 0.0;
    const bool loadAvailable = parseProcLoadAvg(readTextFile(QStringLiteral("/proc/loadavg")), l1, l5, l15);
    cpu.insert(QStringLiteral("loadAvailable"), loadAvailable);
    cpu.insert(QStringLiteral("load1"), l1);
    cpu.insert(QStringLiteral("load5"), l5);
    cpu.insert(QStringLiteral("load15"), l15);
    cpu.insert(QStringLiteral("loadText"),
               loadAvailable
                   ? QStringLiteral("%1, %2, %3").arg(l1, 0, 'f', 2).arg(l5, 0, 'f', 2).arg(l15, 0, 'f', 2)
                   : QStringLiteral("Unavailable"));

    // Temperature from valid thermal_zone sensors
    bool tempAvailable = false;
    double tempC = 0.0;
    if (!lightweightMode) {
        const QDir thermalDir(QStringLiteral("/sys/class/thermal"));
        if (thermalDir.exists()) {
            const QStringList zones = thermalDir.entryList({QStringLiteral("thermal_zone*")}, QDir::Dirs);
            for (const QString& zone : zones) {
                const QString tempStr = readTrimmedFile(thermalDir.filePath(zone + QStringLiteral("/temp")));
                bool ok = false;
                const double milli = tempStr.toDouble(&ok);
                if (ok && milli > 0.0 && milli < 150000.0) {
                    tempC = milli / 1000.0;
                    tempAvailable = true;
                    break;
                }
            }
        }
    }
    cpu.insert(QStringLiteral("temperatureAvailable"), tempAvailable);
    cpu.insert(QStringLiteral("temperatureC"), tempC);
    cpu.insert(QStringLiteral("temperatureText"),
               tempAvailable ? (QString::number(tempC, 'f', 1) + QStringLiteral(" °C")) : QStringLiteral("Unavailable"));

    return cpu;
}

QVariantMap SystemMetricsProvider::collectMemory() {
    QVariantMap mem;
    const MemoryInfoSnapshot snap = parseProcMeminfo(readTextFile(QStringLiteral("/proc/meminfo")));
    mem.insert(QStringLiteral("available"), snap.valid);
    if (!snap.valid) {
        mem.insert(QStringLiteral("totalText"), QStringLiteral("Unavailable"));
        mem.insert(QStringLiteral("usedText"), QStringLiteral("Unavailable"));
        mem.insert(QStringLiteral("availableText"), QStringLiteral("Unavailable"));
        mem.insert(QStringLiteral("cachedText"), QStringLiteral("Unavailable"));
        mem.insert(QStringLiteral("swapText"), QStringLiteral("Unavailable"));
        mem.insert(QStringLiteral("usagePercent"), 0.0);
        mem.insert(QStringLiteral("swapPercent"), 0.0);
        mem.insert(QStringLiteral("pressureText"), QStringLiteral("Unavailable"));
        return mem;
    }

    const double usagePct = (snap.totalBytes > 0)
        ? (static_cast<double>(snap.usedBytes) * 100.0) / static_cast<double>(snap.totalBytes)
        : 0.0;
    const double swapPct = (snap.swapTotalBytes > 0)
        ? (static_cast<double>(snap.swapUsedBytes) * 100.0) / static_cast<double>(snap.swapTotalBytes)
        : 0.0;

    QString pressureText = QStringLiteral("Unavailable");
    const QString psi = readTextFile(QStringLiteral("/proc/pressure/memory"));
    if (!psi.isEmpty()) {
        const QString firstLine = psi.section(QLatin1Char('\n'), 0, 0).trimmed();
        if (!firstLine.isEmpty()) {
            pressureText = firstLine;
        }
    }

    mem.insert(QStringLiteral("totalBytes"), static_cast<qulonglong>(snap.totalBytes));
    mem.insert(QStringLiteral("usedBytes"), static_cast<qulonglong>(snap.usedBytes));
    mem.insert(QStringLiteral("availableBytes"), static_cast<qulonglong>(snap.availableBytes));
    mem.insert(QStringLiteral("cachedBytes"), static_cast<qulonglong>(snap.cacheTotalBytes));
    mem.insert(QStringLiteral("swapTotalBytes"), static_cast<qulonglong>(snap.swapTotalBytes));
    mem.insert(QStringLiteral("swapUsedBytes"), static_cast<qulonglong>(snap.swapUsedBytes));
    mem.insert(QStringLiteral("usagePercent"), qRound(usagePct * 10.0) / 10.0);
    mem.insert(QStringLiteral("swapPercent"), qRound(swapPct * 10.0) / 10.0);
    mem.insert(QStringLiteral("totalText"), formatBytes(snap.totalBytes));
    mem.insert(QStringLiteral("usedText"), formatBytes(snap.usedBytes));
    mem.insert(QStringLiteral("availableText"), formatBytes(snap.availableBytes));
    mem.insert(QStringLiteral("cachedText"), formatBytes(snap.cacheTotalBytes));
    mem.insert(QStringLiteral("swapText"),
               snap.swapTotalBytes > 0
                   ? QStringLiteral("%1 / %2").arg(formatBytes(snap.swapUsedBytes), formatBytes(snap.swapTotalBytes))
                   : QStringLiteral("No Swap Configured"));
    mem.insert(QStringLiteral("pressureText"), pressureText);
    return mem;
}

QVariantMap SystemMetricsProvider::collectGraphics() {
    QVariantMap gfx;
    QString driver = QStringLiteral("Unavailable");
    QString deviceName = QStringLiteral("Unavailable");
    QString pciId;
    QString vramText = QStringLiteral("Unavailable");
    bool vramAvailable = false;

    const QDir drmDir(QStringLiteral("/sys/class/drm"));
    if (drmDir.exists()) {
        const QStringList cards = drmDir.entryList({QStringLiteral("card[0-9]")}, QDir::Dirs, QDir::Name);
        for (const QString& card : cards) {
            const QString uevent = readTextFile(drmDir.filePath(card + QStringLiteral("/device/uevent")));
            if (uevent.isEmpty()) {
                continue;
            }
            for (const QString& line : uevent.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                if (line.startsWith(QStringLiteral("DRIVER="))) {
                    driver = line.mid(7).trimmed();
                } else if (line.startsWith(QStringLiteral("PCI_ID="))) {
                    pciId = line.mid(7).trimmed();
                }
            }
            const QString vramStr = readTrimmedFile(drmDir.filePath(card + QStringLiteral("/device/mem_info_vram_total")));
            if (!vramStr.isEmpty()) {
                bool ok = false;
                const uint64_t vram = vramStr.toULongLong(&ok);
                if (ok && vram > 0) {
                    vramText = formatBytes(vram);
                    vramAvailable = true;
                }
            }
            if (driver == QStringLiteral("vmwgfx")) {
                deviceName = QStringLiteral("VMware / VirtualBox VMSVGA (vmwgfx)");
            } else if (!pciId.isEmpty()) {
                deviceName = QStringLiteral("DRM Adapter (%1)").arg(pciId);
            } else {
                deviceName = card;
            }
            break;
        }
    }

    const QString libglSoft = qEnvironmentVariable("LIBGL_ALWAYS_SOFTWARE");
    const QString qpaPlatform = qEnvironmentVariable("QT_QPA_PLATFORM");
    const QString rendererEnv = qEnvironmentVariable("OS_RENDERER_NAME");
    const bool forcedSoftware = (libglSoft == QStringLiteral("1") || libglSoft.toLower() == QStringLiteral("true"));
    const bool isVmwareSvga = (driver == QStringLiteral("vmwgfx") || driver == QStringLiteral("bochs-drm") || driver == QStringLiteral("qxl"));

    QString rendererName = rendererEnv;
    if (rendererName.isEmpty()) {
        if (forcedSoftware || isVmwareSvga) {
            rendererName = QStringLiteral("Mesa LLVMpipe / Software Rasterizer");
        } else if (driver != QStringLiteral("Unavailable")) {
            rendererName = QStringLiteral("EGLFS / KMS (%1)").arg(driver);
        } else {
            rendererName = QStringLiteral("Unavailable");
        }
    }

    const bool softwareRendering = forcedSoftware ||
                                   rendererName.contains(QStringLiteral("llvmpipe"), Qt::CaseInsensitive) ||
                                   rendererName.contains(QStringLiteral("softpipe"), Qt::CaseInsensitive) ||
                                   rendererName.contains(QStringLiteral("software"), Qt::CaseInsensitive) ||
                                   isVmwareSvga;
    const bool hardwareAccelerated = !softwareRendering && (driver != QStringLiteral("Unavailable"));

    QString limitations = QStringLiteral("None detected");
    if (softwareRendering) {
        limitations = QStringLiteral("Software rasterization active (CPU-bound rendering; GPU utilization & VRAM telemetry unavailable).");
    } else if (!vramAvailable) {
        limitations = QStringLiteral("Kernel driver does not expose dedicated GPU utilization or VRAM counters.");
    }

    gfx.insert(QStringLiteral("deviceName"), deviceName);
    gfx.insert(QStringLiteral("driver"), driver);
    gfx.insert(QStringLiteral("renderer"), rendererName);
    gfx.insert(QStringLiteral("backend"), qpaPlatform.isEmpty() ? QStringLiteral("eglfs/kms") : qpaPlatform);
    gfx.insert(QStringLiteral("hardwareAccelerated"), hardwareAccelerated);
    gfx.insert(QStringLiteral("softwareRendering"), softwareRendering);
    gfx.insert(QStringLiteral("vramAvailable"), vramAvailable);
    gfx.insert(QStringLiteral("vramText"), vramText);
    gfx.insert(QStringLiteral("utilizationText"), QStringLiteral("Unavailable"));
    gfx.insert(QStringLiteral("limitations"), limitations);

    cachedGraphics_ = gfx;
    return gfx;
}

QVariantMap SystemMetricsProvider::collectStorage(double elapsedSeconds) {
    QVariantMap storage;
    QVariantList volumes;
    uint64_t rootTotal = 0;
    uint64_t rootUsed = 0;
    uint64_t rootAvail = 0;
    QString rootFs = QStringLiteral("Unavailable");

    const QList<QStorageInfo> mounted = QStorageInfo::mountedVolumes();
    for (const QStorageInfo& vol : mounted) {
        if (!vol.isValid() || !vol.isReady() || vol.bytesTotal() <= 0) {
            continue;
        }
        const QString fsType = QString::fromUtf8(vol.fileSystemType());
        if (fsType == QStringLiteral("tmpfs") || fsType == QStringLiteral("devtmpfs") ||
            fsType == QStringLiteral("squashfs") || fsType == QStringLiteral("overlay")) {
            continue;
        }
        const uint64_t total = static_cast<uint64_t>(vol.bytesTotal());
        const uint64_t avail = static_cast<uint64_t>(vol.bytesAvailable());
        const uint64_t used = (total > avail) ? (total - avail) : 0ULL;
        const double usedPct = total > 0 ? (static_cast<double>(used) * 100.0) / static_cast<double>(total) : 0.0;

        volumes.append(QVariantMap{
            {QStringLiteral("mountPoint"), vol.rootPath()},
            {QStringLiteral("device"), QString::fromUtf8(vol.device())},
            {QStringLiteral("filesystem"), fsType.isEmpty() ? QStringLiteral("Unknown") : fsType},
            {QStringLiteral("totalBytes"), static_cast<qulonglong>(total)},
            {QStringLiteral("usedBytes"), static_cast<qulonglong>(used)},
            {QStringLiteral("availableBytes"), static_cast<qulonglong>(avail)},
            {QStringLiteral("totalText"), formatBytes(total)},
            {QStringLiteral("usedText"), formatBytes(used)},
            {QStringLiteral("availableText"), formatBytes(avail)},
            {QStringLiteral("usagePercent"), qRound(usedPct * 10.0) / 10.0},
            {QStringLiteral("readOnly"), vol.isReadOnly()}
        });

        if (vol.rootPath() == QStringLiteral("/")) {
            rootTotal = total;
            rootUsed = used;
            rootAvail = avail;
            rootFs = fsType;
        }
    }

    double readBytesPerSec = 0.0;
    double writeBytesPerSec = 0.0;
    bool ioAvailable = false;
    const QString diskstats = readTextFile(QStringLiteral("/proc/diskstats"));
    if (!diskstats.isEmpty()) {
        const DiskIoCounters current = parseProcDiskstats(diskstats);
        if (hasPrevDisk_ && elapsedSeconds > 0.05) {
            const uint64_t dRead = (current.sectorsRead >= prevDisk_.sectorsRead)
                ? (current.sectorsRead - prevDisk_.sectorsRead) : 0ULL;
            const uint64_t dWrite = (current.sectorsWritten >= prevDisk_.sectorsWritten)
                ? (current.sectorsWritten - prevDisk_.sectorsWritten) : 0ULL;
            readBytesPerSec = (static_cast<double>(dRead) * 512.0) / elapsedSeconds;
            writeBytesPerSec = (static_cast<double>(dWrite) * 512.0) / elapsedSeconds;
            ioAvailable = true;
        }
        prevDisk_ = current;
        hasPrevDisk_ = true;
    }

    const double rootPct = rootTotal > 0 ? (static_cast<double>(rootUsed) * 100.0) / static_cast<double>(rootTotal) : 0.0;
    storage.insert(QStringLiteral("volumes"), volumes);
    storage.insert(QStringLiteral("rootTotalText"), rootTotal > 0 ? formatBytes(rootTotal) : QStringLiteral("Unavailable"));
    storage.insert(QStringLiteral("rootUsedText"), rootTotal > 0 ? formatBytes(rootUsed) : QStringLiteral("Unavailable"));
    storage.insert(QStringLiteral("rootAvailableText"), rootTotal > 0 ? formatBytes(rootAvail) : QStringLiteral("Unavailable"));
    storage.insert(QStringLiteral("rootFilesystem"), rootFs);
    storage.insert(QStringLiteral("rootUsagePercent"), qRound(rootPct * 10.0) / 10.0);
    storage.insert(QStringLiteral("ioAvailable"), ioAvailable);
    storage.insert(QStringLiteral("readBytesPerSec"), readBytesPerSec);
    storage.insert(QStringLiteral("writeBytesPerSec"), writeBytesPerSec);
    storage.insert(QStringLiteral("readRateText"), ioAvailable ? formatRateBytesPerSec(readBytesPerSec) : QStringLiteral("Unavailable"));
    storage.insert(QStringLiteral("writeRateText"), ioAvailable ? formatRateBytesPerSec(writeBytesPerSec) : QStringLiteral("Unavailable"));
    storage.insert(QStringLiteral("healthText"), QStringLiteral("Unavailable (SMART requires elevated access)"));
    return storage;
}

QVariantMap SystemMetricsProvider::collectNetwork(double elapsedSeconds) {
    QVariantMap net;
    const QMap<QString, NetIoCounters> counters = parseProcNetDev(readTextFile(QStringLiteral("/proc/net/dev")));

    double totalDownBps = 0.0;
    double totalUpBps = 0.0;
    uint64_t totalRxBytes = 0;
    uint64_t totalTxBytes = 0;

    QVariantList interfaces;
    for (const QNetworkInterface& iface : QNetworkInterface::allInterfaces()) {
        const QString name = iface.name();
        if (iface.flags().testFlag(QNetworkInterface::IsLoopBack)) {
            continue;
        }
        const bool isUp = iface.flags().testFlag(QNetworkInterface::IsUp) &&
                          iface.flags().testFlag(QNetworkInterface::IsRunning);
        QStringList ips;
        for (const QNetworkAddressEntry& entry : iface.addressEntries()) {
            const QHostAddress addr = entry.ip();
            if (addr.protocol() == QAbstractSocket::IPv4Protocol ||
                (addr.protocol() == QAbstractSocket::IPv6Protocol && !addr.isLinkLocal())) {
                ips.append(addr.toString());
            }
        }

        const NetIoCounters cur = counters.value(name);
        double downBps = 0.0;
        double upBps = 0.0;
        if (hasPrevNet_ && prevNet_.contains(name) && elapsedSeconds > 0.05) {
            const NetIoCounters prev = prevNet_.value(name);
            downBps = (cur.rxBytes >= prev.rxBytes) ? static_cast<double>(cur.rxBytes - prev.rxBytes) / elapsedSeconds : 0.0;
            upBps = (cur.txBytes >= prev.txBytes) ? static_cast<double>(cur.txBytes - prev.txBytes) / elapsedSeconds : 0.0;
        }
        totalDownBps += downBps;
        totalUpBps += upBps;
        totalRxBytes += cur.rxBytes;
        totalTxBytes += cur.txBytes;

        interfaces.append(QVariantMap{
            {QStringLiteral("name"), name},
            {QStringLiteral("connected"), isUp && !ips.isEmpty()},
            {QStringLiteral("statusText"), isUp ? (ips.isEmpty() ? QStringLiteral("Up (No IP)") : QStringLiteral("Connected")) : QStringLiteral("Disconnected")},
            {QStringLiteral("ipAddress"), ips.isEmpty() ? QStringLiteral("Unavailable") : ips.join(QStringLiteral(", "))},
            {QStringLiteral("macAddress"), iface.hardwareAddress().isEmpty() ? QStringLiteral("Unavailable") : iface.hardwareAddress()},
            {QStringLiteral("rxBytesText"), formatBytes(cur.rxBytes)},
            {QStringLiteral("txBytesText"), formatBytes(cur.txBytes)},
            {QStringLiteral("downRateText"), formatRateBytesPerSec(downBps)},
            {QStringLiteral("upRateText"), formatRateBytesPerSec(upBps)}
        });
    }

    if (!counters.isEmpty()) {
        prevNet_ = counters;
        hasPrevNet_ = true;
    }

    net.insert(QStringLiteral("interfaces"), interfaces);
    net.insert(QStringLiteral("downBytesPerSec"), totalDownBps);
    net.insert(QStringLiteral("upBytesPerSec"), totalUpBps);
    net.insert(QStringLiteral("downRateText"), formatRateBytesPerSec(totalDownBps));
    net.insert(QStringLiteral("upRateText"), formatRateBytesPerSec(totalUpBps));
    net.insert(QStringLiteral("totalRxText"), formatBytes(totalRxBytes));
    net.insert(QStringLiteral("totalTxText"), formatBytes(totalTxBytes));
    return net;
}

QVariantMap SystemMetricsProvider::collectSystemInfo() {
    QVariantMap sys;
    const QMap<QString, QString> osRel = parseOsRelease(readTextFile(QStringLiteral("/etc/os-release")));
    const QString osName = osRel.value(QStringLiteral("PRETTY_NAME"), QSysInfo::prettyProductName());

    uint64_t uptimeSeconds = 0;
    bool uptimeAvailable = false;
    const QString uptimeTextRaw = readTrimmedFile(QStringLiteral("/proc/uptime"));
    if (!uptimeTextRaw.isEmpty()) {
        bool ok = false;
        const double up = uptimeTextRaw.section(QLatin1Char(' '), 0, 0).toDouble(&ok);
        if (ok && up >= 0.0) {
            uptimeSeconds = static_cast<uint64_t>(up);
            uptimeAvailable = true;
        }
    }

    QString activeUser = qEnvironmentVariable("USER");
#ifdef Q_OS_LINUX
    if (activeUser.isEmpty()) {
        if (struct passwd* pw = getpwuid(getuid())) {
            activeUser = QString::fromLocal8Bit(pw->pw_name);
        }
    }
#endif
    if (activeUser.isEmpty()) {
        activeUser = QStringLiteral("Unavailable");
    }

    const QDateTime bootTime = uptimeAvailable
        ? QDateTime::currentDateTime().addSecs(-static_cast<qint64>(uptimeSeconds))
        : QDateTime();

    sys.insert(QStringLiteral("osVersion"), osName);
    sys.insert(QStringLiteral("kernelVersion"), QSysInfo::kernelType() + QLatin1Char(' ') + QSysInfo::kernelVersion());
    sys.insert(QStringLiteral("architecture"), QSysInfo::currentCpuArchitecture());
    sys.insert(QStringLiteral("hostname"), QSysInfo::machineHostName());
    sys.insert(QStringLiteral("activeUser"), activeUser);
    sys.insert(QStringLiteral("uptimeText"), uptimeAvailable ? formatUptime(uptimeSeconds) : QStringLiteral("Unavailable"));
    sys.insert(QStringLiteral("bootTimeText"), bootTime.isValid() ? bootTime.toString(QStringLiteral("yyyy-MM-dd hh:mm:ss")) : QStringLiteral("Unavailable"));

    cachedSystemInfo_ = sys;
    return sys;
}

QVariantMap SystemMetricsProvider::collectOverview(double elapsedSeconds, bool lightweightMode) {
    QVariantMap out;
    out.insert(QStringLiteral("cpu"), collectCpu(lightweightMode));
    out.insert(QStringLiteral("memory"), collectMemory());
    out.insert(QStringLiteral("graphics"), collectGraphics());
    out.insert(QStringLiteral("storage"), collectStorage(elapsedSeconds));
    out.insert(QStringLiteral("network"), collectNetwork(elapsedSeconds));
    out.insert(QStringLiteral("system"), collectSystemInfo());
    return out;
}

} // namespace os::sysmon
