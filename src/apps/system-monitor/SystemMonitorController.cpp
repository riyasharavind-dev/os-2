#include "SystemMonitorController.hpp"
#include "AudioManager.hpp"

#include <QDateTime>
#include <QSettings>
#include <QtConcurrent/QtConcurrentRun>

namespace os::sysmon {

SystemMonitorController::SystemMonitorController(QObject* parent)
    : QObject(parent) {
    loadSettings();
    activeSection_ = defaultSection_;
    history_.setMaxSamples(historyCapacity_);
    pollTimer_.setInterval(updateIntervalMs_);
    connect(&pollTimer_, &QTimer::timeout, this, &SystemMonitorController::onPollTick);

    connect(&servicesWatcher_, &QFutureWatcher<ServiceStartupSnapshot>::finished, this, [this]() {
        servicesSnapshot_ = servicesWatcher_.result();
        servicesLoading_ = false;
        servicesLoadedOnce_ = true;
        emit servicesUpdated();
    });

    connect(&auditWatcher_, &QFutureWatcher<AuditRunOutput>::finished, this, [this]() {
        const AuditRunOutput result = auditWatcher_.result();
        auditRunning_ = false;
        if (result.cancelled) {
            lastActionSuccess_ = false;
            lastActionMessage_ = QStringLiteral("System audit cancelled by user.");
            emit lastActionChanged();
        } else {
            currentAuditReport_ = result.report;
            lastActionSuccess_ = true;
            lastActionMessage_ = QStringLiteral("System audit completed (%1).")
                .arg(result.report.value(QStringLiteral("id")).toString());
            emit lastActionChanged();
            refreshReports();
        }
        emit auditStateChanged();
    });

    savedReports_ = auditEngine_.listSavedReports();
    if (!savedReports_.isEmpty()) {
        currentAuditReport_ = auditEngine_.loadReport(savedReports_.first().toMap().value(QStringLiteral("id")).toString());
    }
}

SystemMonitorController::~SystemMonitorController() {
    pollTimer_.stop();
    if (auditCancelFlag_) {
        auditCancelFlag_->store(true);
    }
    if (servicesWatcher_.isRunning()) {
        servicesWatcher_.waitForFinished();
    }
    if (auditWatcher_.isRunning()) {
        auditWatcher_.waitForFinished();
    }
}

void SystemMonitorController::setAudioManager(os::audio::AudioManager* audioManager) {
    audioManager_ = audioManager;
}

void SystemMonitorController::setReportsDirectory(const QString& dir) {
    auditEngine_.setReportsDirectory(dir);
    refreshReports();
}

void SystemMonitorController::setActive(bool active) {
    if (active_ == active) {
        return;
    }
    active_ = active;
    if (active_) {
        sampleClock_.restart();
        onPollTick();
        pollTimer_.start(updateIntervalMs_);
        if (activeSection_ == QStringLiteral("services") && !servicesLoadedOnce_) {
            refreshServices();
        }
    } else {
        pollTimer_.stop();
    }
    emit activeChanged();
}

void SystemMonitorController::setActiveSection(const QString& section) {
    if (section.isEmpty() || activeSection_ == section) {
        return;
    }
    activeSection_ = section;
    emit activeSectionChanged();

    if (active_) {
        if (activeSection_ == QStringLiteral("processes")) {
            refreshProcessesInternal();
        } else if (activeSection_ == QStringLiteral("services") && !servicesLoadedOnce_ && !servicesLoading_) {
            refreshServices();
        } else if (activeSection_ == QStringLiteral("reports")) {
            refreshReports();
        }
    }
}

void SystemMonitorController::setPaused(bool paused) {
    if (history_.isPaused() == paused) {
        return;
    }
    history_.setPaused(paused);
    emit pausedChanged();
}

void SystemMonitorController::refreshNow() {
    onPollTick();
    if (activeSection_ == QStringLiteral("services")) {
        refreshServices();
    } else if (activeSection_ == QStringLiteral("reports")) {
        refreshReports();
    }
}

void SystemMonitorController::onPollTick() {
    const double elapsedSec = sampleClock_.isValid()
        ? qMax(0.1, static_cast<double>(sampleClock_.restart()) / 1000.0)
        : (static_cast<double>(updateIntervalMs_) / 1000.0);

    overview_ = metrics_.collectOverview(elapsedSec, lightweightMode_);

    const QVariantMap cpu = overview_.value(QStringLiteral("cpu")).toMap();
    const QVariantMap mem = overview_.value(QStringLiteral("memory")).toMap();
    const QVariantMap stor = overview_.value(QStringLiteral("storage")).toMap();
    const QVariantMap net = overview_.value(QStringLiteral("network")).toMap();

    ResourceSample sample;
    sample.cpuPercent = cpu.value(QStringLiteral("usagePercent")).toDouble();
    sample.ramPercent = mem.value(QStringLiteral("usagePercent")).toDouble();
    sample.swapPercent = mem.value(QStringLiteral("swapPercent")).toDouble();
    sample.diskReadKBps = stor.value(QStringLiteral("readBytesPerSec")).toDouble() / 1024.0;
    sample.diskWriteKBps = stor.value(QStringLiteral("writeBytesPerSec")).toDouble() / 1024.0;
    sample.netDownKBps = net.value(QStringLiteral("downBytesPerSec")).toDouble() / 1024.0;
    sample.netUpKBps = net.value(QStringLiteral("upBytesPerSec")).toDouble() / 1024.0;
    sample.timestampMs = QDateTime::currentMSecsSinceEpoch();
    history_.addSample(sample);

    emit metricsUpdated();

    if (activeSection_ == QStringLiteral("processes")) {
        refreshProcessesInternal();
    }
}

void SystemMonitorController::refreshProcessesInternal() {
    const uint64_t totalMem = overview_.value(QStringLiteral("memory")).toMap()
        .value(QStringLiteral("totalBytes")).toULongLong();
    processes_ = processManager_.collectProcesses(
        processFilter_, processSearch_, processSortBy_, processSortDesc_, totalMem, lightweightMode_);
    emit processesUpdated();
}

void SystemMonitorController::clearHistory() {
    history_.clear();
    emit metricsUpdated();
}

void SystemMonitorController::setProcessFilter(const QString& filter) {
    if (processFilter_ == filter) return;
    processFilter_ = filter;
    emit processFilterChanged();
    if (active_) refreshProcessesInternal();
}

void SystemMonitorController::setProcessSearch(const QString& search) {
    if (processSearch_ == search) return;
    processSearch_ = search;
    emit processSearchChanged();
    if (active_) refreshProcessesInternal();
}

void SystemMonitorController::setProcessSortBy(const QString& sortBy) {
    if (processSortBy_ == sortBy) {
        processSortDesc_ = !processSortDesc_;
    } else {
        processSortBy_ = sortBy;
        processSortDesc_ = (sortBy != QStringLiteral("name") && sortBy != QStringLiteral("user"));
    }
    emit processSortChanged();
    if (active_) refreshProcessesInternal();
}

void SystemMonitorController::setProcessSortDesc(bool desc) {
    if (processSortDesc_ == desc) return;
    processSortDesc_ = desc;
    emit processSortChanged();
    if (active_) refreshProcessesInternal();
}

void SystemMonitorController::inspectProcess(qint64 pid) {
    selectedProcessDetails_ = processManager_.inspectProcessDetails(pid);
    emit selectedProcessChanged();
}

bool SystemMonitorController::endProcess(qint64 pid) {
    const ProcessActionResult res = processManager_.endProcess(pid);
    lastActionSuccess_ = res.ok;
    lastActionMessage_ = res.message;
    emit lastActionChanged();
    if (res.ok && active_) {
        refreshProcessesInternal();
    }
    return res.ok;
}

bool SystemMonitorController::forceTerminateProcess(qint64 pid) {
    const ProcessActionResult res = processManager_.forceTerminateProcess(pid);
    lastActionSuccess_ = res.ok;
    lastActionMessage_ = res.message;
    emit lastActionChanged();
    if (res.ok && active_) {
        refreshProcessesInternal();
    }
    return res.ok;
}

void SystemMonitorController::refreshServices() {
    if (servicesLoading_) {
        return;
    }
    servicesLoading_ = true;
    emit servicesUpdated();
    servicesWatcher_.setFuture(QtConcurrent::run([]() {
        ServiceStartupMonitor mon;
        return mon.collectAll();
    }));
}

void SystemMonitorController::loadServiceLog(const QString& unitName, bool userScope) {
    ServiceStartupMonitor mon;
    serviceLogText_ = mon.fetchServiceLog(unitName, userScope);
    emit serviceLogUpdated();
}

AudioAuditContext SystemMonitorController::buildAudioContext() const {
    AudioAuditContext ctx;
    if (!audioManager_) {
        ctx.available = false;
        return ctx;
    }
    ctx.available = true;
    ctx.hardwareDetected = audioManager_->hardwareDetected();
    ctx.serverAvailable = audioManager_->serverAvailable();
    ctx.pipewireActive = audioManager_->pipewireActive();
    ctx.wireplumberActive = audioManager_->wireplumberActive();
    ctx.pulseCompatActive = audioManager_->pulseCompatActive();
    ctx.statusText = audioManager_->statusText();
    return ctx;
}

void SystemMonitorController::startAudit() {
    if (auditRunning_) {
        return;
    }
    auditRunning_ = true;
    auditCancelFlag_ = std::make_shared<std::atomic_bool>(false);
    emit auditStateChanged();

    const auto flag = auditCancelFlag_;
    const AudioAuditContext audioCtx = buildAudioContext();
    const QString dir = auditEngine_.reportsDirectory();
    const int retention = reportRetentionCount_;

    auditWatcher_.setFuture(QtConcurrent::run([flag, audioCtx, dir, retention]() {
        SystemAuditEngine engine(dir);
        return engine.runAudit(flag, audioCtx, retention);
    }));
}

void SystemMonitorController::cancelAudit() {
    if (auditRunning_ && auditCancelFlag_) {
        auditCancelFlag_->store(true);
    }
}

void SystemMonitorController::refreshReports() {
    savedReports_ = auditEngine_.listSavedReports();
    emit reportsUpdated();
}

void SystemMonitorController::openReport(const QString& reportId) {
    const QVariantMap loaded = auditEngine_.loadReport(reportId);
    if (!loaded.isEmpty()) {
        currentAuditReport_ = loaded;
        emit auditStateChanged();
    }
}

bool SystemMonitorController::deleteReport(const QString& reportId) {
    const bool ok = auditEngine_.deleteReport(reportId);
    if (ok) {
        if (currentAuditReport_.value(QStringLiteral("id")).toString() == reportId) {
            currentAuditReport_.clear();
            emit auditStateChanged();
        }
        refreshReports();
    }
    return ok;
}

QString SystemMonitorController::exportReportText(const QString& reportId) {
    const QString path = auditEngine_.exportReportText(reportId);
    lastActionSuccess_ = !path.isEmpty();
    lastActionMessage_ = path.isEmpty()
        ? QStringLiteral("Failed to export text report.")
        : QStringLiteral("Exported text report: %1").arg(path);
    emit lastActionChanged();
    return path;
}

QString SystemMonitorController::exportReportHtml(const QString& reportId) {
    const QString path = auditEngine_.exportReportHtml(reportId);
    lastActionSuccess_ = !path.isEmpty();
    lastActionMessage_ = path.isEmpty()
        ? QStringLiteral("Failed to export HTML report.")
        : QStringLiteral("Exported HTML report: %1").arg(path);
    emit lastActionChanged();
    return path;
}

void SystemMonitorController::compareReports(const QString& baselineId, const QString& currentId) {
    reportComparison_ = auditEngine_.compareReports(baselineId, currentId);
    emit reportsUpdated();
}

void SystemMonitorController::setUpdateIntervalMs(int ms) {
    const int clamped = qBound(500, ms, 10000);
    if (updateIntervalMs_ == clamped) return;
    updateIntervalMs_ = clamped;
    pollTimer_.setInterval(updateIntervalMs_);
    saveSettings();
    emit settingsChanged();
}

void SystemMonitorController::setHistoryCapacity(int cap) {
    const int clamped = qBound(30, cap, 600);
    if (historyCapacity_ == clamped) return;
    historyCapacity_ = clamped;
    history_.setMaxSamples(historyCapacity_);
    saveSettings();
    emit settingsChanged();
}

void SystemMonitorController::setDefaultSection(const QString& section) {
    if (section.isEmpty() || defaultSection_ == section) return;
    defaultSection_ = section;
    saveSettings();
    emit settingsChanged();
}

void SystemMonitorController::setReportRetentionCount(int count) {
    const int clamped = qBound(5, count, 100);
    if (reportRetentionCount_ == clamped) return;
    reportRetentionCount_ = clamped;
    saveSettings();
    emit settingsChanged();
}

void SystemMonitorController::setLightweightMode(bool enabled) {
    if (lightweightMode_ == enabled) return;
    lightweightMode_ = enabled;
    saveSettings();
    emit settingsChanged();
}

void SystemMonitorController::resetSettingsToDefaults() {
    updateIntervalMs_ = 2000;
    historyCapacity_ = 120;
    defaultSection_ = QStringLiteral("overview");
    reportRetentionCount_ = 20;
    lightweightMode_ = false;
    history_.setMaxSamples(historyCapacity_);
    pollTimer_.setInterval(updateIntervalMs_);
    saveSettings();
    emit settingsChanged();
}

void SystemMonitorController::loadSettings() {
    QSettings s(QStringLiteral("ProjectOS"), QStringLiteral("SystemMonitor"));
    updateIntervalMs_ = qBound(500, s.value(QStringLiteral("updateIntervalMs"), 2000).toInt(), 10000);
    historyCapacity_ = qBound(30, s.value(QStringLiteral("historyCapacity"), 120).toInt(), 600);
    defaultSection_ = s.value(QStringLiteral("defaultSection"), QStringLiteral("overview")).toString();
    reportRetentionCount_ = qBound(5, s.value(QStringLiteral("reportRetentionCount"), 20).toInt(), 100);
    lightweightMode_ = s.value(QStringLiteral("lightweightMode"), false).toBool();
}

void SystemMonitorController::saveSettings() {
    QSettings s(QStringLiteral("ProjectOS"), QStringLiteral("SystemMonitor"));
    s.setValue(QStringLiteral("updateIntervalMs"), updateIntervalMs_);
    s.setValue(QStringLiteral("historyCapacity"), historyCapacity_);
    s.setValue(QStringLiteral("defaultSection"), defaultSection_);
    s.setValue(QStringLiteral("reportRetentionCount"), reportRetentionCount_);
    s.setValue(QStringLiteral("lightweightMode"), lightweightMode_);
}

} // namespace os::sysmon
