#include "ProcessManager.hpp"
#include "ResourceHistoryManager.hpp"
#include "ServiceStartupMonitor.hpp"
#include "SystemAuditEngine.hpp"
#include "SystemMetricsProvider.hpp"
#include "SystemMonitorController.hpp"

#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using namespace os::sysmon;

int main(int argc, char* argv[]) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);

    // 1. /proc/stat parsing
    {
        const QString statSample = QStringLiteral(
            "cpu  100 10 50 800 20 5 15 0 0 0\n"
            "cpu0 50 5 25 400 10 2 8 0 0 0\n"
            "cpu1 50 5 25 400 10 3 7 0 0 0\n");
        CpuStatSnapshot agg;
        QVector<CpuStatSnapshot> cores;
        CHECK(SystemMetricsProvider::parseProcStat(statSample, agg, cores));
        CHECK(cores.size() == 2);
        CHECK(agg.user == 100);
        CHECK(agg.idle == 800);
        CHECK(agg.total() == 1000);
        CHECK(agg.busy() == 180);
    }

    // 2. /proc/meminfo parsing (actual used vs cache)
    {
        const QString memSample = QStringLiteral(
            "MemTotal:        2048000 kB\n"
            "MemFree:          200000 kB\n"
            "MemAvailable:    1024000 kB\n"
            "Buffers:           64000 kB\n"
            "Cached:           700000 kB\n"
            "SReclaimable:      60000 kB\n"
            "SwapTotal:        512000 kB\n"
            "SwapFree:         400000 kB\n");
        const MemoryInfoSnapshot mem = SystemMetricsProvider::parseProcMeminfo(memSample);
        CHECK(mem.valid);
        CHECK(mem.totalBytes == 2048000ULL * 1024ULL);
        CHECK(mem.availableBytes == 1024000ULL * 1024ULL);
        CHECK(mem.usedBytes == 1024000ULL * 1024ULL);
        CHECK(mem.cacheTotalBytes == (64000ULL + 700000ULL + 60000ULL) * 1024ULL);
        CHECK(mem.swapUsedBytes == 112000ULL * 1024ULL);
    }

    // 3. /proc/loadavg, /proc/diskstats, /proc/net/dev, /etc/os-release
    {
        double l1 = 0, l5 = 0, l15 = 0;
        CHECK(SystemMetricsProvider::parseProcLoadAvg(QStringLiteral("0.42 0.35 0.28 1/210 1234\n"), l1, l5, l15));
        CHECK(l1 > 0.41 && l1 < 0.43);

        const QString diskSample = QStringLiteral(
            "   8       0 sda 100 0 2048 10 50 0 1024 5 0 15 15\n"
            "   8       1 sda1 90 0 1800 9 40 0 900 4 0 13 13\n");
        const DiskIoCounters disk = SystemMetricsProvider::parseProcDiskstats(diskSample);
        CHECK(disk.sectorsRead == 2048);
        CHECK(disk.sectorsWritten == 1024);

        const QString netSample = QStringLiteral(
            "Inter-|   Receive | Transmit\n"
            " face |bytes packets errs drop fifo frame compressed multicast|bytes packets\n"
            "    lo: 1000 10 0 0 0 0 0 0 1000 10 0 0 0 0 0 0\n"
            "  eth0: 50000 50 0 0 0 0 0 0 12000 20 0 0 0 0 0 0\n");
        const auto net = SystemMetricsProvider::parseProcNetDev(netSample);
        CHECK(net.contains(QStringLiteral("eth0")));
        CHECK(net.value(QStringLiteral("eth0")).rxBytes == 50000);
        CHECK(net.value(QStringLiteral("eth0")).txBytes == 12000);

        const auto osRel = SystemMetricsProvider::parseOsRelease(QStringLiteral("PRETTY_NAME=\"Ubuntu 24.04.5 LTS\"\n"));
        CHECK(osRel.value(QStringLiteral("PRETTY_NAME")) == QStringLiteral("Ubuntu 24.04.5 LTS"));
    }

    // 4. ProcessManager parsing & safety protections
    {
        const QString statLine = QStringLiteral("4321 (Web Content (1)) S 1000 4321 4321 0 -1 4194304 100 0 0 0 120 30 0 0 20 0 8 0 99999 0 0");
        const ParsedProcStat ps = ProcessManager::parseProcPidStat(statLine);
        CHECK(ps.valid);
        CHECK(ps.pid == 4321);
        CHECK(ps.comm == QStringLiteral("Web Content (1)"));
        CHECK(ps.state == QStringLiteral("S"));
        CHECK(ps.ppid == 1000);
        CHECK(ps.utime == 120);
        CHECK(ps.stime == 30);
        CHECK(ps.threads == 8);

        CHECK(ProcessManager::isProtectedProcess(1, 0, 900, QStringLiteral("systemd")));
        CHECK(ProcessManager::isProtectedProcess(900, 1, 900, QStringLiteral("os-shell")));
        CHECK(ProcessManager::isProtectedProcess(50, 2, 900, QStringLiteral("kworker/0:1")));
        CHECK(ProcessManager::isProtectedProcess(320, 1, 900, QStringLiteral("pipewire")));
        CHECK(!ProcessManager::isProtectedProcess(5000, 900, 900, QStringLiteral("test-worker")));
    }

    // 5. ResourceHistoryManager bounded ring buffer + pause
    {
        ResourceHistoryManager hist(10);
        for (int i = 0; i < 25; ++i) {
            ResourceSample s;
            s.cpuPercent = static_cast<double>(i);
            hist.addSample(s);
        }
        CHECK(hist.count() == 10);
        CHECK(hist.cpuSeries().first().toDouble() == 15.0);
        CHECK(hist.cpuSeries().last().toDouble() == 24.0);

        hist.setPaused(true);
        ResourceSample extra;
        extra.cpuPercent = 99.0;
        hist.addSample(extra);
        CHECK(hist.count() == 10);
        CHECK(hist.cpuSeries().last().toDouble() == 24.0);
    }

    // 6. ServiceStartupMonitor validation & parsing
    {
        CHECK(ServiceStartupMonitor::isValidUnitName(QStringLiteral("os-session.service")));
        CHECK(ServiceStartupMonitor::isValidUnitName(QStringLiteral("user@1000.service")));
        CHECK(!ServiceStartupMonitor::isValidUnitName(QStringLiteral("foo.service; rm -rf /")));
        CHECK(!ServiceStartupMonitor::isValidUnitName(QString()));

        const QString unitsOut = QStringLiteral(
            "os-session.service loaded active running Project OS Desktop Session\n"
            "broken.service loaded failed failed Broken Test Daemon\n");
        const QVariantList parsed = ServiceStartupMonitor::parseSystemctlListUnits(unitsOut, false);
        CHECK(parsed.size() == 2);
        CHECK(!parsed.at(0).toMap().value(QStringLiteral("failed")).toBool());
        CHECK(parsed.at(1).toMap().value(QStringLiteral("failed")).toBool());
    }

    // 7. SystemAuditEngine diagnostics, save, export, compare, delete
    {
        QTemporaryDir tmpDir;
        CHECK(tmpDir.isValid());
        SystemAuditEngine engine(tmpDir.path());

        QVariantMap overview;
        overview.insert(QStringLiteral("cpu"), QVariantMap{{QStringLiteral("usagePercent"), 95.0}, {QStringLiteral("load1"), 5.0}, {QStringLiteral("logicalCores"), 2}});
        overview.insert(QStringLiteral("memory"), QVariantMap{{QStringLiteral("usagePercent"), 92.0}, {QStringLiteral("swapPercent"), 10.0}, {QStringLiteral("usedText"), QStringLiteral("1.8 GB")}, {QStringLiteral("availableText"), QStringLiteral("150 MB")}, {QStringLiteral("cachedText"), QStringLiteral("100 MB")}, {QStringLiteral("totalText"), QStringLiteral("2.0 GB")}, {QStringLiteral("swapText"), QStringLiteral("50 MB / 500 MB")}});
        overview.insert(QStringLiteral("graphics"), QVariantMap{{QStringLiteral("softwareRendering"), true}, {QStringLiteral("renderer"), QStringLiteral("Mesa LLVMpipe")}, {QStringLiteral("driver"), QStringLiteral("vmwgfx")}, {QStringLiteral("backend"), QStringLiteral("eglfs")}});
        overview.insert(QStringLiteral("storage"), QVariantMap{{QStringLiteral("rootUsagePercent"), 91.0}, {QStringLiteral("rootAvailableText"), QStringLiteral("1.0 GB")}, {QStringLiteral("rootUsedText"), QStringLiteral("18 GB")}, {QStringLiteral("rootTotalText"), QStringLiteral("19 GB")}, {QStringLiteral("rootFilesystem"), QStringLiteral("ext4")}});
        overview.insert(QStringLiteral("network"), QVariantMap{{QStringLiteral("interfaces"), QVariantList{}}});
        overview.insert(QStringLiteral("system"), QVariantMap{{QStringLiteral("activeUser"), QStringLiteral("os")}, {QStringLiteral("kernelVersion"), QStringLiteral("Linux 6.8")}});

        AudioAuditContext audioCtx;
        audioCtx.available = true;
        audioCtx.hardwareDetected = true;
        audioCtx.serverAvailable = true;
        audioCtx.statusText = QStringLiteral("PipeWire Active");

        const QVariantList findings = SystemAuditEngine::evaluateDiagnostics(overview, 1, audioCtx, false);
        CHECK(!findings.isEmpty());
        bool sawCpuHigh = false, sawMemCrit = false, sawGfxSoft = false, sawStorageCrit = false, sawSvcFailed = false;
        for (const QVariant& v : findings) {
            const QString id = v.toMap().value(QStringLiteral("id")).toString();
            if (id == QStringLiteral("cpu_saturation")) sawCpuHigh = true;
            if (id == QStringLiteral("mem_critical")) sawMemCrit = true;
            if (id == QStringLiteral("gfx_software")) sawGfxSoft = true;
            if (id == QStringLiteral("storage_full")) sawStorageCrit = true;
            if (id == QStringLiteral("services_failed")) sawSvcFailed = true;
        }
        CHECK(sawCpuHigh && sawMemCrit && sawGfxSoft && sawStorageCrit && sawSvcFailed);

        auto cancelFlag = std::make_shared<std::atomic_bool>(true);
        const AuditRunOutput cancelledOut = engine.runAudit(cancelFlag, audioCtx, 10);
        CHECK(cancelledOut.cancelled);

        auto runFlag = std::make_shared<std::atomic_bool>(false);
        const AuditRunOutput completedOut = engine.runAudit(runFlag, audioCtx, 10);
        CHECK(!completedOut.cancelled);
        const QString reportId = completedOut.report.value(QStringLiteral("id")).toString();
        CHECK(!reportId.isEmpty());
        CHECK(!engine.listSavedReports().isEmpty());

        const QString txtPath = engine.exportReportText(reportId);
        const QString htmlPath = engine.exportReportHtml(reportId);
        CHECK(!txtPath.isEmpty() && QFile::exists(txtPath));
        CHECK(!htmlPath.isEmpty() && QFile::exists(htmlPath));
        CHECK(engine.deleteReport(reportId));
    }

    // 8. SystemMonitorController lifecycle & QML instantiation
    {
        std::cout << "[system_monitor_test] Step 8: controller lifecycle\n" << std::flush;
        QTemporaryDir tmpDir;
        CHECK(tmpDir.isValid());
        SystemMonitorController ctrl;
        ctrl.setReportsDirectory(tmpDir.path());
        CHECK(!ctrl.isTimerRunning());
        ctrl.setActive(true);
        CHECK(ctrl.isTimerRunning());
        ctrl.setActive(false);
        CHECK(!ctrl.isTimerRunning());

        std::cout << "[system_monitor_test] Step 8: QML instantiation\n" << std::flush;
        QQmlEngine engine;
        engine.rootContext()->setContextProperty(QStringLiteral("systemMonitorController"), &ctrl);
        QQmlComponent comp(&engine, QUrl(QStringLiteral("qrc:/qml/apps/SystemMonitorWindow.qml")));
        if (comp.isError()) {
            std::cerr << comp.errorString().toStdString() << "\n";
        }
        CHECK(comp.status() == QQmlComponent::Ready);
        QObject* obj = comp.create();
        CHECK(obj != nullptr);
        CHECK(ctrl.isTimerRunning());
        QCoreApplication::processEvents();
        delete obj;
        QCoreApplication::processEvents();
    }

    std::cout << "All system_monitor_test checks passed.\n";
    return 0;
}
