#include "SystemAuditEngine.hpp"
#include "ProcessManager.hpp"
#include "ServiceStartupMonitor.hpp"
#include "SystemMetricsProvider.hpp"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTextStream>

#ifdef Q_OS_LINUX
#include <unistd.h>
#endif

namespace os::sysmon {

namespace {

QString defaultReportsDir() {
    const QString base = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    return (base.isEmpty() ? QDir::homePath() + QStringLiteral("/.local/share/os") : base) +
           QStringLiteral("/system-monitor/reports");
}

bool isValidReportId(const QString& id) {
    static const QRegularExpression kIdRe(QStringLiteral("^[a-zA-Z0-9_-]+$"));
    return !id.isEmpty() && id.size() <= 80 && kIdRe.match(id).hasMatch();
}

} // namespace

SystemAuditEngine::SystemAuditEngine(const QString& reportsDir)
    : reportsDir_(reportsDir.isEmpty() ? defaultReportsDir() : reportsDir) {}

void SystemAuditEngine::setReportsDirectory(const QString& dir) {
    if (!dir.isEmpty()) {
        reportsDir_ = dir;
    }
}

QVariantMap SystemAuditEngine::makeFinding(const QString& id,
                                           const QString& category,
                                           const QString& title,
                                           const QString& severity,
                                           const QString& confidence,
                                           const QString& summary,
                                           const QString& evidence,
                                           const QString& rootCause,
                                           const QString& recommendation) {
    return QVariantMap{
        {QStringLiteral("id"), id},
        {QStringLiteral("category"), category},
        {QStringLiteral("title"), title},
        {QStringLiteral("severity"), severity},
        {QStringLiteral("confidence"), confidence},
        {QStringLiteral("summary"), summary},
        {QStringLiteral("evidence"), evidence},
        {QStringLiteral("rootCause"), rootCause},
        {QStringLiteral("recommendation"), recommendation}
    };
}

QVariantList SystemAuditEngine::evaluateDiagnostics(const QVariantMap& overview,
                                                    int failedServiceCount,
                                                    const AudioAuditContext& audioCtx,
                                                    bool runningAsRoot) {
    QVariantList findings;
    const QVariantMap cpu = overview.value(QStringLiteral("cpu")).toMap();
    const QVariantMap mem = overview.value(QStringLiteral("memory")).toMap();
    const QVariantMap gfx = overview.value(QStringLiteral("graphics")).toMap();
    const QVariantMap storage = overview.value(QStringLiteral("storage")).toMap();
    const QVariantMap net = overview.value(QStringLiteral("network")).toMap();
    const QVariantMap sys = overview.value(QStringLiteral("system")).toMap();

    // A. CPU Audit
    const double cpuUsage = cpu.value(QStringLiteral("usagePercent")).toDouble();
    const double load1 = cpu.value(QStringLiteral("load1")).toDouble();
    const int cores = qMax(1, cpu.value(QStringLiteral("logicalCores"), 1).toInt());
    if (cpuUsage >= 90.0 || load1 > cores * 2.0) {
        findings.append(makeFinding(
            QStringLiteral("cpu_saturation"), QStringLiteral("CPU"),
            QStringLiteral("High CPU Load / Saturation"), QStringLiteral("High"), QStringLiteral("Confirmed"),
            QStringLiteral("CPU usage is %1% with 1-min load average %2 across %3 logical cores.").arg(cpuUsage, 0, 'f', 1).arg(load1, 0, 'f', 2).arg(cores),
            QStringLiteral("usage=%1%, load1=%2, cores=%3").arg(cpuUsage, 0, 'f', 1).arg(load1, 0, 'f', 2).arg(cores),
            QStringLiteral("Active workloads or software rendering are saturating available CPU capacity."),
            QStringLiteral("Inspect top CPU consumers in Processes or reduce background tasks.")));
    } else {
        findings.append(makeFinding(
            QStringLiteral("cpu_healthy"), QStringLiteral("CPU"),
            QStringLiteral("CPU Capacity Within Normal Range"), QStringLiteral("Informational"), QStringLiteral("Confirmed"),
            QStringLiteral("CPU utilization is %1% (load1 %2 on %3 cores).").arg(cpuUsage, 0, 'f', 1).arg(load1, 0, 'f', 2).arg(cores),
            QStringLiteral("model=%1, freq=%2").arg(cpu.value(QStringLiteral("model")).toString(), cpu.value(QStringLiteral("frequencyText")).toString()),
            QStringLiteral("No sustained CPU bottleneck observed."),
            QStringLiteral("No action needed.")));
    }

    // B. Memory Audit
    const double ramPct = mem.value(QStringLiteral("usagePercent")).toDouble();
    const double swapPct = mem.value(QStringLiteral("swapPercent")).toDouble();
    if (ramPct >= 90.0) {
        findings.append(makeFinding(
            QStringLiteral("mem_critical"), QStringLiteral("Memory"),
            QStringLiteral("Critical Memory Pressure"), QStringLiteral("Critical"), QStringLiteral("Confirmed"),
            QStringLiteral("Actual RAM usage is %1% (%2 used, %3 available).").arg(ramPct, 0, 'f', 1).arg(mem.value(QStringLiteral("usedText")).toString(), mem.value(QStringLiteral("availableText")).toString()),
            QStringLiteral("used=%1, cached=%2, swap=%3").arg(mem.value(QStringLiteral("usedText")).toString(), mem.value(QStringLiteral("cachedText")).toString(), mem.value(QStringLiteral("swapText")).toString()),
            QStringLiteral("Active applications exceed comfortable physical RAM headroom."),
            QStringLiteral("Close memory-heavy applications (e.g. Browser tabs) or allocate more VM RAM.")));
    } else if (ramPct >= 75.0 || swapPct >= 50.0) {
        findings.append(makeFinding(
            QStringLiteral("mem_elevated"), QStringLiteral("Memory"),
            QStringLiteral("Elevated Memory Usage"), QStringLiteral("Medium"), QStringLiteral("Confirmed"),
            QStringLiteral("RAM usage is %1% (Swap %2%).").arg(ramPct, 0, 'f', 1).arg(swapPct, 0, 'f', 1),
            QStringLiteral("used=%1 / %2").arg(mem.value(QStringLiteral("usedText")).toString(), mem.value(QStringLiteral("totalText")).toString()),
            QStringLiteral("Moderate memory pressure detected."),
            QStringLiteral("Monitor memory-intensive processes if sluggishness occurs.")));
    } else {
        findings.append(makeFinding(
            QStringLiteral("mem_healthy"), QStringLiteral("Memory"),
            QStringLiteral("Memory Headroom Healthy"), QStringLiteral("Informational"), QStringLiteral("Confirmed"),
            QStringLiteral("RAM usage is %1% (%2 available, %3 filesystem cache).").arg(ramPct, 0, 'f', 1).arg(mem.value(QStringLiteral("availableText")).toString(), mem.value(QStringLiteral("cachedText")).toString()),
            QStringLiteral("total=%1, swap=%2").arg(mem.value(QStringLiteral("totalText")).toString(), mem.value(QStringLiteral("swapText")).toString()),
            QStringLiteral("Sufficient physical memory is available."),
            QStringLiteral("No action needed.")));
    }

    // C. Graphics Audit
    if (gfx.value(QStringLiteral("softwareRendering")).toBool()) {
        findings.append(makeFinding(
            QStringLiteral("gfx_software"), QStringLiteral("Graphics"),
            QStringLiteral("Software Rendering Active (No GPU Acceleration)"), QStringLiteral("Medium"), QStringLiteral("Confirmed"),
            QStringLiteral("Desktop is rendering via %1 instead of hardware GPU acceleration.").arg(gfx.value(QStringLiteral("renderer")).toString()),
            QStringLiteral("driver=%1, backend=%2").arg(gfx.value(QStringLiteral("driver")).toString(), gfx.value(QStringLiteral("backend")).toString()),
            QStringLiteral("VirtualBox/VM graphics driver or environment uses software rasterization."),
            QStringLiteral("Enable 3D acceleration / supported GPU passthrough if higher UI frame rates are required.")));
    } else {
        findings.append(makeFinding(
            QStringLiteral("gfx_info"), QStringLiteral("Graphics"),
            QStringLiteral("Graphics Subsystem Telemetry"), QStringLiteral("Informational"),
            gfx.value(QStringLiteral("hardwareAccelerated")).toBool() ? QStringLiteral("Confirmed") : QStringLiteral("Unsupported"),
            QStringLiteral("Driver: %1, Renderer: %2").arg(gfx.value(QStringLiteral("driver")).toString(), gfx.value(QStringLiteral("renderer")).toString()),
            gfx.value(QStringLiteral("limitations")).toString(),
            QStringLiteral("Standard DRM/EGLFS display configuration."),
            QStringLiteral("No action needed.")));
    }

    // D. Storage Audit
    const double rootPct = storage.value(QStringLiteral("rootUsagePercent")).toDouble();
    if (rootPct >= 90.0) {
        findings.append(makeFinding(
            QStringLiteral("storage_full"), QStringLiteral("Storage"),
            QStringLiteral("Root Filesystem Critically Full"), QStringLiteral("Critical"), QStringLiteral("Confirmed"),
            QStringLiteral("Root filesystem (/) is %1% full (%2 free).").arg(rootPct, 0, 'f', 1).arg(storage.value(QStringLiteral("rootAvailableText")).toString()),
            QStringLiteral("used=%1 / %2 (%3)").arg(storage.value(QStringLiteral("rootUsedText")).toString(), storage.value(QStringLiteral("rootTotalText")).toString(), storage.value(QStringLiteral("rootFilesystem")).toString()),
            QStringLiteral("Low disk space risks OS update failures and log/cache write errors."),
            QStringLiteral("Free disk space in Downloads, caches, or expand virtual disk.")));
    } else if (rootPct >= 80.0) {
        findings.append(makeFinding(
            QStringLiteral("storage_warn"), QStringLiteral("Storage"),
            QStringLiteral("Root Filesystem Approaching Capacity"), QStringLiteral("Medium"), QStringLiteral("Confirmed"),
            QStringLiteral("Root filesystem (/) is %1% used.").arg(rootPct, 0, 'f', 1),
            QStringLiteral("available=%1").arg(storage.value(QStringLiteral("rootAvailableText")).toString()),
            QStringLiteral("Disk utilization exceeds 80%."),
            QStringLiteral("Consider cleaning unused files or old update caches.")));
    } else {
        findings.append(makeFinding(
            QStringLiteral("storage_ok"), QStringLiteral("Storage"),
            QStringLiteral("Storage Capacity Healthy"), QStringLiteral("Informational"), QStringLiteral("Confirmed"),
            QStringLiteral("Root filesystem (/) is %1% used (%2 free).").arg(rootPct, 0, 'f', 1).arg(storage.value(QStringLiteral("rootAvailableText")).toString()),
            QStringLiteral("fs=%1").arg(storage.value(QStringLiteral("rootFilesystem")).toString()),
            QStringLiteral("Adequate free disk space."),
            QStringLiteral("No action needed.")));
    }

    // E. Services Audit
    if (failedServiceCount > 0) {
        findings.append(makeFinding(
            QStringLiteral("services_failed"), QStringLiteral("Services"),
            QStringLiteral("Failed Systemd Units Detected"), QStringLiteral("High"), QStringLiteral("Confirmed"),
            QStringLiteral("%1 systemd service unit(s) are currently in a failed state.").arg(failedServiceCount),
            QStringLiteral("failedCount=%1").arg(failedServiceCount),
            QStringLiteral("One or more system or user services exited abnormally."),
            QStringLiteral("Inspect the Startup & Services section and view unit logs.")));
    } else {
        findings.append(makeFinding(
            QStringLiteral("services_ok"), QStringLiteral("Services"),
            QStringLiteral("No Failed Systemd Services"), QStringLiteral("Informational"), QStringLiteral("Confirmed"),
            QStringLiteral("All inspected system and user services report healthy states."),
            QStringLiteral("failedCount=0"),
            QStringLiteral("No service crashes detected."),
            QStringLiteral("No action needed.")));
    }

    // F. Audio / Application Health Audit
    if (audioCtx.available) {
        if (!audioCtx.hardwareDetected) {
            findings.append(makeFinding(
                QStringLiteral("audio_no_hw"), QStringLiteral("Audio & Apps"),
                QStringLiteral("No Audio Output Hardware Detected"), QStringLiteral("Low"), QStringLiteral("Confirmed"),
                QStringLiteral("ALSA reported no sound cards (%1).").arg(audioCtx.statusText),
                QStringLiteral("pipewire=%1, wireplumber=%2").arg(audioCtx.pipewireActive).arg(audioCtx.wireplumberActive),
                QStringLiteral("VM audio controller may be disabled or missing driver."),
                QStringLiteral("Enable virtual audio hardware (e.g. Intel HDA / AC97) in VM settings.")));
        } else if (!audioCtx.serverAvailable) {
            findings.append(makeFinding(
                QStringLiteral("audio_server_down"), QStringLiteral("Audio & Apps"),
                QStringLiteral("Audio Server Unavailable"), QStringLiteral("High"), QStringLiteral("Confirmed"),
                QStringLiteral("Audio hardware exists, but PipeWire/Pulse compatibility server is not active."),
                audioCtx.statusText,
                QStringLiteral("User session audio daemons failed to start or crashed."),
                QStringLiteral("Check pipewire, wireplumber, and pipewire-pulse user services.")));
        } else {
            findings.append(makeFinding(
                QStringLiteral("audio_ok"), QStringLiteral("Audio & Apps"),
                QStringLiteral("System Audio Stack Operational"), QStringLiteral("Informational"), QStringLiteral("Confirmed"),
                QStringLiteral("PipeWire, WirePlumber, and PulseAudio compatibility are active."),
                audioCtx.statusText,
                QStringLiteral("OS audio routing is ready."),
                QStringLiteral("No action needed.")));
        }
    }

    // G. Network connectivity check
    const QVariantList ifaces = net.value(QStringLiteral("interfaces")).toList();
    bool anyConnected = false;
    for (const QVariant& v : ifaces) {
        if (v.toMap().value(QStringLiteral("connected")).toBool()) {
            anyConnected = true;
            break;
        }
    }
    if (!anyConnected) {
        findings.append(makeFinding(
            QStringLiteral("net_offline"), QStringLiteral("Network"),
            QStringLiteral("No Active Network Interface with IP"), QStringLiteral("Low"), QStringLiteral("Confirmed"),
            QStringLiteral("No non-loopback network interface currently holds an IP address."),
            QStringLiteral("interfaces=%1").arg(ifaces.size()),
            QStringLiteral("Network cable/Wi-Fi disconnected or DHCP lease missing."),
            QStringLiteral("Check network configuration in Control Center or Settings.")));
    }

    // H. Security & Session Integrity Audit
    if (runningAsRoot) {
        findings.append(makeFinding(
            QStringLiteral("sec_root_session"), QStringLiteral("Security"),
            QStringLiteral("Desktop Monitor Running as Root"), QStringLiteral("High"), QStringLiteral("Confirmed"),
            QStringLiteral("The current UI process has UID 0 (root)."),
            QStringLiteral("user=%1").arg(sys.value(QStringLiteral("activeUser")).toString()),
            QStringLiteral("Running GUI shells/applications as root increases attack surface."),
            QStringLiteral("Run the desktop session under a standard unprivileged OS user.")));
    } else {
        findings.append(makeFinding(
            QStringLiteral("sec_least_privilege"), QStringLiteral("Security"),
            QStringLiteral("Least-Privilege User Session Verified"), QStringLiteral("Informational"), QStringLiteral("Confirmed"),
            QStringLiteral("System Monitor runs under unprivileged user '%1'.").arg(sys.value(QStringLiteral("activeUser")).toString()),
            QStringLiteral("kernel=%1").arg(sys.value(QStringLiteral("kernelVersion")).toString()),
            QStringLiteral("Process isolation and least-privilege boundaries are respected."),
            QStringLiteral("No action needed.")));
    }

    return findings;
}

AuditRunOutput SystemAuditEngine::runAudit(const std::shared_ptr<std::atomic_bool>& cancelFlag,
                                           const AudioAuditContext& audioCtx,
                                           int retentionLimit) const {
    AuditRunOutput out;
    auto isCancelled = [&cancelFlag]() {
        return cancelFlag && cancelFlag->load();
    };

    if (isCancelled()) {
        out.cancelled = true;
        return out;
    }

    SystemMetricsProvider metrics;
    metrics.collectOverview(0.0, false); // Prime baseline
    if (isCancelled()) {
        out.cancelled = true;
        return out;
    }

    const QVariantMap overview = metrics.collectOverview(0.5, false);
    if (isCancelled()) {
        out.cancelled = true;
        return out;
    }

    ServiceStartupMonitor svcMon;
    const ServiceStartupSnapshot svcSnap = svcMon.collectAll();
    if (isCancelled()) {
        out.cancelled = true;
        return out;
    }

    ProcessManager procMon;
    const uint64_t totalMem = overview.value(QStringLiteral("memory")).toMap().value(QStringLiteral("totalBytes")).toULongLong();
    procMon.collectProcesses(QStringLiteral("all"), QString(), QStringLiteral("cpu"), true, totalMem, false);
    const QVariantList procs = procMon.collectProcesses(QStringLiteral("all"), QString(), QStringLiteral("memory"), true, totalMem, false);

    if (isCancelled()) {
        out.cancelled = true;
        return out;
    }

    bool runningAsRoot = false;
#ifdef Q_OS_LINUX
    runningAsRoot = (::geteuid() == 0);
#endif

    const QVariantList findings = evaluateDiagnostics(overview, svcSnap.failedCount, audioCtx, runningAsRoot);

    int criticalCount = 0, highCount = 0, mediumCount = 0, lowCount = 0, infoCount = 0;
    for (const QVariant& v : findings) {
        const QString sev = v.toMap().value(QStringLiteral("severity")).toString();
        if (sev == QStringLiteral("Critical")) ++criticalCount;
        else if (sev == QStringLiteral("High")) ++highCount;
        else if (sev == QStringLiteral("Medium")) ++mediumCount;
        else if (sev == QStringLiteral("Low")) ++lowCount;
        else ++infoCount;
    }

    const QDateTime now = QDateTime::currentDateTime();
    const QString reportId = QStringLiteral("audit_") + now.toString(QStringLiteral("yyyyMMdd_HHmmss_zzz"));

    QVariantList topMemoryProcs;
    for (int i = 0; i < qMin(5, procs.size()); ++i) {
        topMemoryProcs.append(procs.at(i));
    }

    const QVariantMap report{
        {QStringLiteral("id"), reportId},
        {QStringLiteral("timestamp"), now.toString(Qt::ISODate)},
        {QStringLiteral("displayTime"), now.toString(QStringLiteral("yyyy-MM-dd hh:mm:ss"))},
        {QStringLiteral("summary"), QVariantMap{
            {QStringLiteral("totalFindings"), findings.size()},
            {QStringLiteral("criticalCount"), criticalCount},
            {QStringLiteral("highCount"), highCount},
            {QStringLiteral("mediumCount"), mediumCount},
            {QStringLiteral("lowCount"), lowCount},
            {QStringLiteral("infoCount"), infoCount},
            {QStringLiteral("failedServices"), svcSnap.failedCount},
            {QStringLiteral("processCount"), procs.size()},
            {QStringLiteral("ramUsagePercent"), overview.value(QStringLiteral("memory")).toMap().value(QStringLiteral("usagePercent")).toDouble()},
            {QStringLiteral("rootUsagePercent"), overview.value(QStringLiteral("storage")).toMap().value(QStringLiteral("rootUsagePercent")).toDouble()},
            {QStringLiteral("cpuUsagePercent"), overview.value(QStringLiteral("cpu")).toMap().value(QStringLiteral("usagePercent")).toDouble()}
        }},
        {QStringLiteral("systemInfo"), overview.value(QStringLiteral("system"))},
        {QStringLiteral("graphicsInfo"), overview.value(QStringLiteral("graphics"))},
        {QStringLiteral("bootTiming"), svcSnap.bootTiming},
        {QStringLiteral("topProcesses"), topMemoryProcs},
        {QStringLiteral("findings"), findings}
    };

    QDir().mkpath(reportsDir_);
    QFile outFile(QDir(reportsDir_).filePath(reportId + QStringLiteral(".json")));
    if (outFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        outFile.write(QJsonDocument::fromVariant(report).toJson(QJsonDocument::Indented));
        outFile.close();
    }

    enforceRetention(retentionLimit);
    out.report = report;
    return out;
}

void SystemAuditEngine::enforceRetention(int retentionLimit) const {
    if (retentionLimit <= 0) {
        return;
    }
    QDir dir(reportsDir_);
    if (!dir.exists()) {
        return;
    }
    const QFileInfoList files = dir.entryInfoList({QStringLiteral("audit_*.json")}, QDir::Files, QDir::Name | QDir::Reversed);
    for (int i = retentionLimit; i < files.size(); ++i) {
        QFile::remove(files.at(i).absoluteFilePath());
    }
}

QVariantList SystemAuditEngine::listSavedReports() const {
    QVariantList list;
    QDir dir(reportsDir_);
    if (!dir.exists()) {
        return list;
    }
    const QFileInfoList files = dir.entryInfoList({QStringLiteral("audit_*.json")}, QDir::Files, QDir::Name | QDir::Reversed);
    for (const QFileInfo& fi : files) {
        QFile f(fi.absoluteFilePath());
        if (!f.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
        if (!doc.isObject()) {
            continue;
        }
        const QVariantMap full = doc.object().toVariantMap();
        const QVariantMap sum = full.value(QStringLiteral("summary")).toMap();
        list.append(QVariantMap{
            {QStringLiteral("id"), full.value(QStringLiteral("id"))},
            {QStringLiteral("displayTime"), full.value(QStringLiteral("displayTime"))},
            {QStringLiteral("filePath"), fi.absoluteFilePath()},
            {QStringLiteral("criticalCount"), sum.value(QStringLiteral("criticalCount")).toInt()},
            {QStringLiteral("highCount"), sum.value(QStringLiteral("highCount")).toInt()},
            {QStringLiteral("mediumCount"), sum.value(QStringLiteral("mediumCount")).toInt()},
            {QStringLiteral("totalFindings"), sum.value(QStringLiteral("totalFindings")).toInt()},
            {QStringLiteral("ramUsagePercent"), sum.value(QStringLiteral("ramUsagePercent")).toDouble()},
            {QStringLiteral("rootUsagePercent"), sum.value(QStringLiteral("rootUsagePercent")).toDouble()}
        });
    }
    return list;
}

QVariantMap SystemAuditEngine::loadReport(const QString& reportId) const {
    if (!isValidReportId(reportId)) {
        return {};
    }
    QFile f(QDir(reportsDir_).filePath(reportId + QStringLiteral(".json")));
    if (!f.open(QIODevice::ReadOnly)) {
        return {};
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    return doc.isObject() ? doc.object().toVariantMap() : QVariantMap{};
}

bool SystemAuditEngine::deleteReport(const QString& reportId) const {
    if (!isValidReportId(reportId)) {
        return false;
    }
    QDir dir(reportsDir_);
    bool removed = QFile::remove(dir.filePath(reportId + QStringLiteral(".json")));
    QFile::remove(dir.filePath(reportId + QStringLiteral(".txt")));
    QFile::remove(dir.filePath(reportId + QStringLiteral(".html")));
    return removed;
}

QString SystemAuditEngine::exportReportText(const QString& reportId) const {
    const QVariantMap r = loadReport(reportId);
    if (r.isEmpty()) {
        return {};
    }
    QDir().mkpath(reportsDir_);
    const QString outPath = QDir(reportsDir_).filePath(reportId + QStringLiteral(".txt"));
    QFile f(outPath);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        return {};
    }
    QTextStream out(&f);
    const QVariantMap sum = r.value(QStringLiteral("summary")).toMap();
    const QVariantMap sys = r.value(QStringLiteral("systemInfo")).toMap();
    out << "Project OS - System Audit Report\n";
    out << "================================\n";
    out << "Report ID : " << reportId << "\n";
    out << "Generated : " << r.value(QStringLiteral("displayTime")).toString() << "\n";
    out << "OS / Host : " << sys.value(QStringLiteral("osVersion")).toString()
        << " (" << sys.value(QStringLiteral("hostname")).toString() << ")\n";
    out << "Kernel    : " << sys.value(QStringLiteral("kernelVersion")).toString() << "\n";
    out << "Findings  : Critical=" << sum.value(QStringLiteral("criticalCount")).toInt()
        << " High=" << sum.value(QStringLiteral("highCount")).toInt()
        << " Medium=" << sum.value(QStringLiteral("mediumCount")).toInt()
        << " Low=" << sum.value(QStringLiteral("lowCount")).toInt() << "\n\n";

    const QVariantList findings = r.value(QStringLiteral("findings")).toList();
    for (const QVariant& v : findings) {
        const QVariantMap m = v.toMap();
        out << "[" << m.value(QStringLiteral("severity")).toString() << "] "
            << "(" << m.value(QStringLiteral("category")).toString() << ") "
            << m.value(QStringLiteral("title")).toString() << "\n";
        out << "  Summary       : " << m.value(QStringLiteral("summary")).toString() << "\n";
        out << "  Evidence      : " << m.value(QStringLiteral("evidence")).toString() << "\n";
        out << "  Recommendation: " << m.value(QStringLiteral("recommendation")).toString() << "\n\n";
    }
    f.close();
    return outPath;
}

QString SystemAuditEngine::exportReportHtml(const QString& reportId) const {
    const QVariantMap r = loadReport(reportId);
    if (r.isEmpty()) {
        return {};
    }
    QDir().mkpath(reportsDir_);
    const QString outPath = QDir(reportsDir_).filePath(reportId + QStringLiteral(".html"));
    QFile f(outPath);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        return {};
    }
    QTextStream out(&f);
    const QVariantMap sum = r.value(QStringLiteral("summary")).toMap();
    out << "<!doctype html><html><head><meta charset='utf-8'><title>System Audit " << reportId.toHtmlEscaped()
        << "</title><style>body{font-family:sans-serif;margin:24px;color:#0f172a}h1{margin-bottom:4px}.card{border:1px solid #cbd5e1;border-radius:8px;padding:12px;margin:10px 0}</style></head><body>";
    out << "<h1>System Audit Report</h1><p>ID: " << reportId.toHtmlEscaped()
        << " | Time: " << r.value(QStringLiteral("displayTime")).toString().toHtmlEscaped()
        << " | Critical: " << sum.value(QStringLiteral("criticalCount")).toInt()
        << " | High: " << sum.value(QStringLiteral("highCount")).toInt() << "</p>";
    for (const QVariant& v : r.value(QStringLiteral("findings")).toList()) {
        const QVariantMap m = v.toMap();
        out << "<div class='card'><strong>[" << m.value(QStringLiteral("severity")).toString().toHtmlEscaped()
            << "] " << m.value(QStringLiteral("title")).toString().toHtmlEscaped() << "</strong><p>"
            << m.value(QStringLiteral("summary")).toString().toHtmlEscaped() << "</p><small>Evidence: "
            << m.value(QStringLiteral("evidence")).toString().toHtmlEscaped() << "</small><p><em>Action: "
            << m.value(QStringLiteral("recommendation")).toString().toHtmlEscaped() << "</em></p></div>";
    }
    out << "</body></html>";
    f.close();
    return outPath;
}

QVariantMap SystemAuditEngine::compareReports(const QString& baselineId, const QString& currentId) const {
    const QVariantMap base = loadReport(baselineId);
    const QVariantMap cur = loadReport(currentId);
    if (base.isEmpty() || cur.isEmpty()) {
        return QVariantMap{{QStringLiteral("valid"), false}, {QStringLiteral("error"), QStringLiteral("Both reports must exist to compare.")}};
    }
    const QVariantMap bs = base.value(QStringLiteral("summary")).toMap();
    const QVariantMap cs = cur.value(QStringLiteral("summary")).toMap();
    const double ramDelta = cs.value(QStringLiteral("ramUsagePercent")).toDouble() - bs.value(QStringLiteral("ramUsagePercent")).toDouble();
    const double diskDelta = cs.value(QStringLiteral("rootUsagePercent")).toDouble() - bs.value(QStringLiteral("rootUsagePercent")).toDouble();
    const int failedDelta = cs.value(QStringLiteral("failedServices")).toInt() - bs.value(QStringLiteral("failedServices")).toInt();
    const int critDelta = cs.value(QStringLiteral("criticalCount")).toInt() - bs.value(QStringLiteral("criticalCount")).toInt();
    const int highDelta = cs.value(QStringLiteral("highCount")).toInt() - bs.value(QStringLiteral("highCount")).toInt();

    return QVariantMap{
        {QStringLiteral("valid"), true},
        {QStringLiteral("baselineId"), baselineId},
        {QStringLiteral("currentId"), currentId},
        {QStringLiteral("ramDeltaPercent"), qRound(ramDelta * 10.0) / 10.0},
        {QStringLiteral("diskDeltaPercent"), qRound(diskDelta * 10.0) / 10.0},
        {QStringLiteral("failedServicesDelta"), failedDelta},
        {QStringLiteral("criticalDelta"), critDelta},
        {QStringLiteral("highDelta"), highDelta}
    };
}

} // namespace os::sysmon
