#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>
#include <cstdint>

namespace os::sysmon {

struct CpuStatSnapshot {
    uint64_t user = 0;
    uint64_t nice = 0;
    uint64_t system = 0;
    uint64_t idle = 0;
    uint64_t iowait = 0;
    uint64_t irq = 0;
    uint64_t softirq = 0;
    uint64_t steal = 0;

    uint64_t total() const {
        return user + nice + system + idle + iowait + irq + softirq + steal;
    }
    uint64_t busy() const {
        return user + nice + system + irq + softirq + steal;
    }
};

struct MemoryInfoSnapshot {
    bool valid = false;
    uint64_t totalBytes = 0;
    uint64_t availableBytes = 0;
    uint64_t freeBytes = 0;
    uint64_t buffersBytes = 0;
    uint64_t cachedBytes = 0;
    uint64_t reclaimableBytes = 0;
    uint64_t usedBytes = 0;
    uint64_t cacheTotalBytes = 0;
    uint64_t swapTotalBytes = 0;
    uint64_t swapFreeBytes = 0;
    uint64_t swapUsedBytes = 0;
};

struct DiskIoCounters {
    uint64_t sectorsRead = 0;
    uint64_t sectorsWritten = 0;
};

struct NetIoCounters {
    uint64_t rxBytes = 0;
    uint64_t txBytes = 0;
};

class SystemMetricsProvider {
public:
    SystemMetricsProvider();

    // Refresh snapshots from /proc, /sys, Qt APIs.
    QVariantMap collectOverview(double elapsedSeconds, bool lightweightMode = false);

    // Static parsers (public for deterministic unit testing).
    static bool parseProcStat(const QString& content,
                              CpuStatSnapshot& aggregate,
                              QVector<CpuStatSnapshot>& perCore);
    static MemoryInfoSnapshot parseProcMeminfo(const QString& content);
    static bool parseProcLoadAvg(const QString& content,
                                 double& load1, double& load5, double& load15);
    static DiskIoCounters parseProcDiskstats(const QString& content);
    static QMap<QString, NetIoCounters> parseProcNetDev(const QString& content);
    static QMap<QString, QString> parseOsRelease(const QString& content);
    static QString formatBytes(uint64_t bytes);
    static QString formatRateBytesPerSec(double bytesPerSec);
    static QString formatUptime(uint64_t seconds);

    QVariantMap lastGraphicsInfo() const { return cachedGraphics_; }
    QVariantMap lastSystemInfo() const { return cachedSystemInfo_; }

private:
    QVariantMap collectCpu(bool lightweightMode);
    QVariantMap collectMemory();
    QVariantMap collectGraphics();
    QVariantMap collectStorage(double elapsedSeconds);
    QVariantMap collectNetwork(double elapsedSeconds);
    QVariantMap collectSystemInfo();

    void loadStaticCpuInfo();

    bool hasPrevCpu_ = false;
    CpuStatSnapshot prevAggregate_;
    QVector<CpuStatSnapshot> prevPerCore_;

    bool hasPrevDisk_ = false;
    DiskIoCounters prevDisk_;

    bool hasPrevNet_ = false;
    QMap<QString, NetIoCounters> prevNet_;

    QString cpuModel_;
    int logicalCores_ = 1;
    QVariantMap cachedGraphics_;
    QVariantMap cachedSystemInfo_;
};

} // namespace os::sysmon
