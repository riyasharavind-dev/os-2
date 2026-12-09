#pragma once

#include <QMap>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <cstdint>

namespace os::sysmon {

struct ParsedProcStat {
    bool valid = false;
    qint64 pid = 0;
    QString comm;
    QString state;
    qint64 ppid = 0;
    uint64_t utime = 0;
    uint64_t stime = 0;
    int threads = 1;
    uint64_t startTimeTicks = 0;
};

struct ProcessActionResult {
    bool ok = false;
    QString message;
};

class ProcessManager {
public:
    ProcessManager() = default;

    QVariantList collectProcesses(const QString& filterMode,
                                  const QString& searchQuery,
                                  const QString& sortBy,
                                  bool sortDescending,
                                  uint64_t totalMemoryBytes,
                                  bool lightweightMode = false);

    QVariantMap inspectProcessDetails(qint64 pid);

    ProcessActionResult endProcess(qint64 pid);
    ProcessActionResult forceTerminateProcess(qint64 pid);

    // Static helpers for unit testing & safety rules
    static ParsedProcStat parseProcPidStat(const QString& content);
    static bool isProtectedProcess(qint64 pid, qint64 ppid, qint64 selfPid, const QString& name);
    static QString classifyApplication(const QString& name, const QString& cmdline, const QString& user);
    static QString humanStateName(const QString& stateCode);

private:
    ProcessActionResult sendSignal(qint64 pid, int sig, const QString& actionLabel);

    QMap<qint64, uint64_t> prevProcJiffies_;
    uint64_t prevTotalCpuJiffies_ = 0;
    bool hasPrevSnapshot_ = false;
};

} // namespace os::sysmon
