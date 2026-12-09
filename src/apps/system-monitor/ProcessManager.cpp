#include "ProcessManager.hpp"
#include "SystemMetricsProvider.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSet>
#include <algorithm>
#include <cerrno>
#include <cstring>

#ifdef Q_OS_LINUX
#include <pwd.h>
#include <signal.h>
#include <unistd.h>
#endif

namespace os::sysmon {

namespace {

QString readProcFile(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QString::fromUtf8(f.readAll());
}

QString readProcCmdline(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        return {};
    }
    QByteArray raw = f.readAll();
    if (raw.isEmpty()) {
        return {};
    }
    raw.replace('\0', ' ');
    return QString::fromUtf8(raw).trimmed();
}

qint64 currentSelfPid() {
#ifdef Q_OS_LINUX
    return static_cast<qint64>(getpid());
#else
    return 0;
#endif
}

QString currentUsername() {
    QString u = qEnvironmentVariable("USER");
#ifdef Q_OS_LINUX
    if (u.isEmpty()) {
        if (struct passwd* pw = getpwuid(getuid())) {
            u = QString::fromLocal8Bit(pw->pw_name);
        }
    }
#endif
    return u;
}

} // namespace

ParsedProcStat ProcessManager::parseProcPidStat(const QString& content) {
    ParsedProcStat out;
    const int openParen = content.indexOf(QLatin1Char('('));
    const int closeParen = content.lastIndexOf(QLatin1Char(')'));
    if (openParen <= 0 || closeParen <= openParen) {
        return out;
    }

    bool okPid = false;
    const qint64 pid = content.left(openParen).trimmed().toLongLong(&okPid);
    if (!okPid || pid <= 0) {
        return out;
    }

    const QString comm = content.mid(openParen + 1, closeParen - openParen - 1);
    const QString rest = content.mid(closeParen + 1).trimmed();
    const QStringList fields = rest.split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    // fields[0] = state (field 3 in proc(5))
    // fields[1] = ppid  (field 4)
    // fields[11] = utime (field 14)
    // fields[12] = stime (field 15)
    // fields[17] = num_threads (field 20)
    // fields[19] = starttime (field 22)
    if (fields.size() < 20) {
        return out;
    }

    out.valid = true;
    out.pid = pid;
    out.comm = comm;
    out.state = fields.at(0);
    out.ppid = fields.at(1).toLongLong();
    out.utime = fields.at(11).toULongLong();
    out.stime = fields.at(12).toULongLong();
    out.threads = qMax(1, fields.at(17).toInt());
    out.startTimeTicks = fields.at(19).toULongLong();
    return out;
}

bool ProcessManager::isProtectedProcess(qint64 pid, qint64 ppid, qint64 selfPid, const QString& name) {
    if (pid <= 2) {
        return true;
    }
    if (selfPid > 0 && pid == selfPid) {
        return true;
    }
    // Kernel threads typically have ppid == 2
    if (ppid == 2) {
        return true;
    }
    static const QSet<QString> kProtectedNames = {
        QStringLiteral("systemd"),
        QStringLiteral("init"),
        QStringLiteral("systemd-journald"),
        QStringLiteral("systemd-logind"),
        QStringLiteral("systemd-udevd"),
        QStringLiteral("dbus-daemon"),
        QStringLiteral("dbus-broker"),
        QStringLiteral("os-shell"),
        QStringLiteral("os-display-probe"),
        QStringLiteral("pipewire"),
        QStringLiteral("wireplumber")
    };
    return kProtectedNames.contains(name.toLower());
}

QString ProcessManager::classifyApplication(const QString& name, const QString& cmdline, const QString& user) {
    const QString lower = (name + QLatin1Char(' ') + cmdline).toLower();
    if (lower.contains(QStringLiteral("os-shell"))) return QStringLiteral("Project OS Shell");
    if (lower.contains(QStringLiteral("os-photos"))) return QStringLiteral("Photos");
    if (lower.contains(QStringLiteral("os-system-monitor"))) return QStringLiteral("System Monitor");
    if (lower.contains(QStringLiteral("qtwebengine")) || lower.contains(QStringLiteral("chromium")) || lower.contains(QStringLiteral("browser"))) {
        return QStringLiteral("Browser / WebEngine");
    }
    if (lower.contains(QStringLiteral("pipewire")) || lower.contains(QStringLiteral("wireplumber"))) {
        return QStringLiteral("OS Audio Service");
    }
    if (lower.contains(QStringLiteral("systemd"))) {
        return QStringLiteral("System Service");
    }
    if (user == QStringLiteral("root")) {
        return QStringLiteral("System Process");
    }
    return QStringLiteral("User Process");
}

QString ProcessManager::humanStateName(const QString& stateCode) {
    if (stateCode == QStringLiteral("R")) return QStringLiteral("Running");
    if (stateCode == QStringLiteral("S")) return QStringLiteral("Sleeping");
    if (stateCode == QStringLiteral("D")) return QStringLiteral("Disk Sleep");
    if (stateCode == QStringLiteral("Z")) return QStringLiteral("Zombie");
    if (stateCode == QStringLiteral("T")) return QStringLiteral("Stopped");
    if (stateCode == QStringLiteral("I")) return QStringLiteral("Idle");
    return stateCode.isEmpty() ? QStringLiteral("Unknown") : stateCode;
}

QVariantList ProcessManager::collectProcesses(const QString& filterMode,
                                              const QString& searchQuery,
                                              const QString& sortBy,
                                              bool sortDescending,
                                              uint64_t totalMemoryBytes,
                                              bool lightweightMode) {
    QVariantList result;

#ifndef Q_OS_LINUX
    Q_UNUSED(filterMode);
    Q_UNUSED(searchQuery);
    Q_UNUSED(sortBy);
    Q_UNUSED(sortDescending);
    Q_UNUSED(totalMemoryBytes);
    Q_UNUSED(lightweightMode);
    return result;
#else
    CpuStatSnapshot agg;
    QVector<CpuStatSnapshot> cores;
    uint64_t totalCpuJiffies = 0;
    if (SystemMetricsProvider::parseProcStat(readProcFile(QStringLiteral("/proc/stat")), agg, cores)) {
        totalCpuJiffies = agg.total();
    }
    const uint64_t cpuDelta = (hasPrevSnapshot_ && totalCpuJiffies > prevTotalCpuJiffies_)
        ? (totalCpuJiffies - prevTotalCpuJiffies_)
        : 0ULL;
    const int cpuCount = qMax(1, cores.size());
    const qint64 selfPid = currentSelfPid();
    const QString me = currentUsername();
    const QString needle = searchQuery.trimmed().toLower();
    const long clkTck = qMax(1L, sysconf(_SC_CLK_TCK));

    QMap<qint64, uint64_t> nextJiffies;
    const QDir procDir(QStringLiteral("/proc"));
    const QStringList entries = procDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);

    for (const QString& entry : entries) {
        bool okPid = false;
        const qint64 pid = entry.toLongLong(&okPid);
        if (!okPid || pid <= 0) {
            continue;
        }

        const QString base = QStringLiteral("/proc/") + entry;
        const ParsedProcStat stat = parseProcPidStat(readProcFile(base + QStringLiteral("/stat")));
        if (!stat.valid) {
            continue;
        }

        const uint64_t procJiffies = stat.utime + stat.stime;
        nextJiffies.insert(pid, procJiffies);

        double cpuPercent = 0.0;
        if (hasPrevSnapshot_ && cpuDelta > 0 && prevProcJiffies_.contains(pid)) {
            const uint64_t prevJ = prevProcJiffies_.value(pid);
            if (procJiffies >= prevJ) {
                cpuPercent = (static_cast<double>(procJiffies - prevJ) * 100.0 * static_cast<double>(cpuCount)) /
                             static_cast<double>(cpuDelta);
                cpuPercent = qBound(0.0, cpuPercent, 100.0 * cpuCount);
            }
        }

        // Memory RSS and UID from /proc/<pid>/status
        uint64_t rssBytes = 0;
        QString userName = QStringLiteral("Unknown");
        const QString statusText = readProcFile(base + QStringLiteral("/status"));
        for (const QString& line : statusText.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (line.startsWith(QStringLiteral("VmRSS:"))) {
                const QString numStr = line.mid(6).trimmed().section(QLatin1Char(' '), 0, 0);
                rssBytes = numStr.toULongLong() * 1024ULL;
            } else if (line.startsWith(QStringLiteral("Uid:"))) {
                const QString uidStr = line.mid(4).trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts).value(0);
                bool okUid = false;
                const uid_t uid = static_cast<uid_t>(uidStr.toUInt(&okUid));
                if (okUid) {
                    if (struct passwd* pw = getpwuid(uid)) {
                        userName = QString::fromLocal8Bit(pw->pw_name);
                    } else {
                        userName = uidStr;
                    }
                }
            }
        }

        const QString cmdline = lightweightMode ? QString() : readProcCmdline(base + QStringLiteral("/cmdline"));
        const QString appGroup = classifyApplication(stat.comm, cmdline, userName);
        const bool isProtected = isProtectedProcess(stat.pid, stat.ppid, selfPid, stat.comm);

        // Filter
        if (filterMode == QStringLiteral("user") && !me.isEmpty() && userName != me) {
            continue;
        }
        if (filterMode == QStringLiteral("apps") &&
            appGroup != QStringLiteral("Project OS Shell") &&
            appGroup != QStringLiteral("Photos") &&
            appGroup != QStringLiteral("System Monitor") &&
            appGroup != QStringLiteral("Browser / WebEngine")) {
            continue;
        }
        if (filterMode == QStringLiteral("services") &&
            appGroup != QStringLiteral("System Service") &&
            appGroup != QStringLiteral("OS Audio Service") &&
            appGroup != QStringLiteral("System Process")) {
            continue;
        }

        if (!needle.isEmpty()) {
            const bool matched = stat.comm.toLower().contains(needle) ||
                                 QString::number(stat.pid).contains(needle) ||
                                 userName.toLower().contains(needle) ||
                                 cmdline.toLower().contains(needle) ||
                                 appGroup.toLower().contains(needle);
            if (!matched) {
                continue;
            }
        }

        const double memPct = totalMemoryBytes > 0
            ? (static_cast<double>(rssBytes) * 100.0) / static_cast<double>(totalMemoryBytes)
            : 0.0;
        const uint64_t cpuSeconds = procJiffies / static_cast<uint64_t>(clkTck);

        result.append(QVariantMap{
            {QStringLiteral("pid"), stat.pid},
            {QStringLiteral("ppid"), stat.ppid},
            {QStringLiteral("name"), stat.comm},
            {QStringLiteral("user"), userName},
            {QStringLiteral("cpuPercent"), qRound(cpuPercent * 10.0) / 10.0},
            {QStringLiteral("memoryBytes"), static_cast<qulonglong>(rssBytes)},
            {QStringLiteral("memoryText"), SystemMetricsProvider::formatBytes(rssBytes)},
            {QStringLiteral("memoryPercent"), qRound(memPct * 10.0) / 10.0},
            {QStringLiteral("state"), humanStateName(stat.state)},
            {QStringLiteral("threads"), stat.threads},
            {QStringLiteral("command"), cmdline.isEmpty() ? stat.comm : cmdline},
            {QStringLiteral("cpuTimeText"), SystemMetricsProvider::formatUptime(cpuSeconds)},
            {QStringLiteral("appGroup"), appGroup},
            {QStringLiteral("protectedProcess"), isProtected}
        });
    }

    prevProcJiffies_ = nextJiffies;
    prevTotalCpuJiffies_ = totalCpuJiffies;
    hasPrevSnapshot_ = true;

    std::sort(result.begin(), result.end(), [&](const QVariant& va, const QVariant& vb) {
        const QVariantMap a = va.toMap();
        const QVariantMap b = vb.toMap();
        auto cmp = [&](const QVariantMap& lhs, const QVariantMap& rhs) -> int {
            if (sortBy == QStringLiteral("memory")) {
                const auto la = lhs.value(QStringLiteral("memoryBytes")).toULongLong();
                const auto rb = rhs.value(QStringLiteral("memoryBytes")).toULongLong();
                if (la != rb) return (la < rb) ? -1 : 1;
            } else if (sortBy == QStringLiteral("pid")) {
                const auto la = lhs.value(QStringLiteral("pid")).toLongLong();
                const auto rb = rhs.value(QStringLiteral("pid")).toLongLong();
                if (la != rb) return (la < rb) ? -1 : 1;
            } else if (sortBy == QStringLiteral("name")) {
                const QString la = lhs.value(QStringLiteral("name")).toString().toLower();
                const QString rb = rhs.value(QStringLiteral("name")).toString().toLower();
                if (la != rb) return (la < rb) ? -1 : 1;
            } else if (sortBy == QStringLiteral("user")) {
                const QString la = lhs.value(QStringLiteral("user")).toString().toLower();
                const QString rb = rhs.value(QStringLiteral("user")).toString().toLower();
                if (la != rb) return (la < rb) ? -1 : 1;
            } else {
                const double la = lhs.value(QStringLiteral("cpuPercent")).toDouble();
                const double rb = rhs.value(QStringLiteral("cpuPercent")).toDouble();
                if (la != rb) return (la < rb) ? -1 : 1;
            }
            const auto pa = lhs.value(QStringLiteral("pid")).toLongLong();
            const auto pb = rhs.value(QStringLiteral("pid")).toLongLong();
            if (pa != pb) return (pa < pb) ? -1 : 1;
            return 0;
        };
        const int c = cmp(a, b);
        return sortDescending ? (c > 0) : (c < 0);
    });

    return result;
#endif
}

QVariantMap ProcessManager::inspectProcessDetails(qint64 pid) {
    QVariantMap details;
    details.insert(QStringLiteral("pid"), pid);
    if (pid <= 0) {
        details.insert(QStringLiteral("available"), false);
        return details;
    }

#ifndef Q_OS_LINUX
    details.insert(QStringLiteral("available"), false);
    details.insert(QStringLiteral("executable"), QStringLiteral("Unavailable"));
    details.insert(QStringLiteral("commandLine"), QStringLiteral("Unavailable"));
    details.insert(QStringLiteral("openFdsText"), QStringLiteral("Unavailable"));
    return details;
#else
    const QString base = QStringLiteral("/proc/%1").arg(pid);
    if (!QDir(base).exists()) {
        details.insert(QStringLiteral("available"), false);
        return details;
    }

    const ParsedProcStat stat = parseProcPidStat(readProcFile(base + QStringLiteral("/stat")));
    const QString cmdline = readProcCmdline(base + QStringLiteral("/cmdline"));
    const QFileInfo exeInfo(base + QStringLiteral("/exe"));
    const QString exeTarget = exeInfo.symLinkTarget();

    QString fdText = QStringLiteral("Unavailable (requires elevated permissions)");
    const QDir fdDir(base + QStringLiteral("/fd"));
    if (fdDir.isReadable()) {
        const QStringList fds = fdDir.entryList(QDir::NoDotAndDotDot | QDir::AllEntries);
        fdText = QString::number(fds.size());
    }

    details.insert(QStringLiteral("available"), stat.valid);
    details.insert(QStringLiteral("name"), stat.comm);
    details.insert(QStringLiteral("ppid"), stat.ppid);
    details.insert(QStringLiteral("state"), humanStateName(stat.state));
    details.insert(QStringLiteral("threads"), stat.threads);
    details.insert(QStringLiteral("executable"), exeTarget.isEmpty() ? QStringLiteral("Unavailable") : exeTarget);
    details.insert(QStringLiteral("commandLine"), cmdline.isEmpty() ? stat.comm : cmdline);
    details.insert(QStringLiteral("openFdsText"), fdText);
    details.insert(QStringLiteral("protectedProcess"),
                   isProtectedProcess(stat.pid, stat.ppid, currentSelfPid(), stat.comm));
    return details;
#endif
}

ProcessActionResult ProcessManager::sendSignal(qint64 pid, int sig, const QString& actionLabel) {
    if (pid <= 0) {
        return {false, QStringLiteral("Invalid process ID.")};
    }
#ifndef Q_OS_LINUX
    Q_UNUSED(sig);
    Q_UNUSED(actionLabel);
    return {false, QStringLiteral("Process signaling is only supported on Linux.")};
#else
    const QString statRaw = readProcFile(QStringLiteral("/proc/%1/stat").arg(pid));
    const ParsedProcStat stat = parseProcPidStat(statRaw);
    if (!stat.valid) {
        return {false, QStringLiteral("Process %1 no longer exists.").arg(pid)};
    }
    if (isProtectedProcess(stat.pid, stat.ppid, currentSelfPid(), stat.comm)) {
        return {false, QStringLiteral("Refused: '%1' (PID %2) is a protected OS/system process.").arg(stat.comm).arg(pid)};
    }
    if (::kill(static_cast<pid_t>(pid), sig) == 0) {
        return {true, QStringLiteral("%1 sent to '%2' (PID %3).").arg(actionLabel, stat.comm).arg(pid)};
    }
    if (errno == EPERM) {
        return {false, QStringLiteral("Permission denied sending %1 to PID %2 (owned by another user/root).").arg(actionLabel).arg(pid)};
    }
    if (errno == ESRCH) {
        return {false, QStringLiteral("Process %1 has already exited.").arg(pid)};
    }
    return {false, QStringLiteral("Failed to %1 PID %2: %3").arg(actionLabel).arg(pid).arg(QString::fromLocal8Bit(std::strerror(errno)))};
#endif
}

ProcessActionResult ProcessManager::endProcess(qint64 pid) {
#ifdef Q_OS_LINUX
    return sendSignal(pid, SIGTERM, QStringLiteral("SIGTERM"));
#else
    return sendSignal(pid, 15, QStringLiteral("SIGTERM"));
#endif
}

ProcessActionResult ProcessManager::forceTerminateProcess(qint64 pid) {
#ifdef Q_OS_LINUX
    return sendSignal(pid, SIGKILL, QStringLiteral("SIGKILL"));
#else
    return sendSignal(pid, 9, QStringLiteral("SIGKILL"));
#endif
}

} // namespace os::sysmon
