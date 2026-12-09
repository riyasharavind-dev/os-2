#pragma once

#include "ProcessManager.hpp"
#include "ResourceHistoryManager.hpp"
#include "ServiceStartupMonitor.hpp"
#include "SystemAuditEngine.hpp"
#include "SystemMetricsProvider.hpp"

#include <QElapsedTimer>
#include <QFutureWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <atomic>
#include <memory>

namespace os::audio {
class AudioManager;
}

namespace os::sysmon {

class SystemMonitorController : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QString activeSection READ activeSection WRITE setActiveSection NOTIFY activeSectionChanged)
    Q_PROPERTY(bool paused READ paused WRITE setPaused NOTIFY pausedChanged)

    // Overview metrics
    Q_PROPERTY(QVariantMap cpuInfo READ cpuInfo NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantMap memoryInfo READ memoryInfo NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantMap graphicsInfo READ graphicsInfo NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantMap storageInfo READ storageInfo NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantMap networkInfo READ networkInfo NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantMap systemInfo READ systemInfo NOTIFY metricsUpdated)

    // Performance history series
    Q_PROPERTY(QVariantList cpuHistory READ cpuHistory NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantList ramHistory READ ramHistory NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantList swapHistory READ swapHistory NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantList diskReadHistory READ diskReadHistory NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantList diskWriteHistory READ diskWriteHistory NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantList netDownHistory READ netDownHistory NOTIFY metricsUpdated)
    Q_PROPERTY(QVariantList netUpHistory READ netUpHistory NOTIFY metricsUpdated)

    // Processes
    Q_PROPERTY(QVariantList processes READ processes NOTIFY processesUpdated)
    Q_PROPERTY(int processCount READ processCount NOTIFY processesUpdated)
    Q_PROPERTY(QString processFilter READ processFilter WRITE setProcessFilter NOTIFY processFilterChanged)
    Q_PROPERTY(QString processSearch READ processSearch WRITE setProcessSearch NOTIFY processSearchChanged)
    Q_PROPERTY(QString processSortBy READ processSortBy WRITE setProcessSortBy NOTIFY processSortChanged)
    Q_PROPERTY(bool processSortDesc READ processSortDesc WRITE setProcessSortDesc NOTIFY processSortChanged)
    Q_PROPERTY(QVariantMap selectedProcessDetails READ selectedProcessDetails NOTIFY selectedProcessChanged)
    Q_PROPERTY(QString lastActionMessage READ lastActionMessage NOTIFY lastActionChanged)
    Q_PROPERTY(bool lastActionSuccess READ lastActionSuccess NOTIFY lastActionChanged)

    // Services & Startup
    Q_PROPERTY(bool servicesLoading READ servicesLoading NOTIFY servicesUpdated)
    Q_PROPERTY(QVariantList systemServices READ systemServices NOTIFY servicesUpdated)
    Q_PROPERTY(QVariantList userServices READ userServices NOTIFY servicesUpdated)
    Q_PROPERTY(QVariantList startupEntries READ startupEntries NOTIFY servicesUpdated)
    Q_PROPERTY(QVariantMap bootTiming READ bootTiming NOTIFY servicesUpdated)
    Q_PROPERTY(int failedServiceCount READ failedServiceCount NOTIFY servicesUpdated)
    Q_PROPERTY(QString serviceLogText READ serviceLogText NOTIFY serviceLogUpdated)

    // System Audit & Reports
    Q_PROPERTY(bool auditRunning READ auditRunning NOTIFY auditStateChanged)
    Q_PROPERTY(QVariantMap currentAuditReport READ currentAuditReport NOTIFY auditStateChanged)
    Q_PROPERTY(QVariantList savedReports READ savedReports NOTIFY reportsUpdated)
    Q_PROPERTY(QVariantMap reportComparison READ reportComparison NOTIFY reportsUpdated)

    // Settings
    Q_PROPERTY(int updateIntervalMs READ updateIntervalMs WRITE setUpdateIntervalMs NOTIFY settingsChanged)
    Q_PROPERTY(int historyCapacity READ historyCapacity WRITE setHistoryCapacity NOTIFY settingsChanged)
    Q_PROPERTY(QString defaultSection READ defaultSection WRITE setDefaultSection NOTIFY settingsChanged)
    Q_PROPERTY(int reportRetentionCount READ reportRetentionCount WRITE setReportRetentionCount NOTIFY settingsChanged)
    Q_PROPERTY(bool lightweightMode READ lightweightMode WRITE setLightweightMode NOTIFY settingsChanged)

public:
    explicit SystemMonitorController(QObject* parent = nullptr);
    ~SystemMonitorController() override;

    void setAudioManager(os::audio::AudioManager* audioManager);
    void setReportsDirectory(const QString& dir);

    bool active() const { return active_; }
    void setActive(bool active);

    QString activeSection() const { return activeSection_; }
    void setActiveSection(const QString& section);

    bool paused() const { return history_.isPaused(); }
    void setPaused(bool paused);

    QVariantMap cpuInfo() const { return overview_.value(QStringLiteral("cpu")).toMap(); }
    QVariantMap memoryInfo() const { return overview_.value(QStringLiteral("memory")).toMap(); }
    QVariantMap graphicsInfo() const { return overview_.value(QStringLiteral("graphics")).toMap(); }
    QVariantMap storageInfo() const { return overview_.value(QStringLiteral("storage")).toMap(); }
    QVariantMap networkInfo() const { return overview_.value(QStringLiteral("network")).toMap(); }
    QVariantMap systemInfo() const { return overview_.value(QStringLiteral("system")).toMap(); }

    QVariantList cpuHistory() const { return history_.cpuSeries(); }
    QVariantList ramHistory() const { return history_.ramSeries(); }
    QVariantList swapHistory() const { return history_.swapSeries(); }
    QVariantList diskReadHistory() const { return history_.diskReadSeries(); }
    QVariantList diskWriteHistory() const { return history_.diskWriteSeries(); }
    QVariantList netDownHistory() const { return history_.netDownSeries(); }
    QVariantList netUpHistory() const { return history_.netUpSeries(); }

    QVariantList processes() const { return processes_; }
    int processCount() const { return processes_.size(); }
    QString processFilter() const { return processFilter_; }
    void setProcessFilter(const QString& filter);
    QString processSearch() const { return processSearch_; }
    void setProcessSearch(const QString& search);
    QString processSortBy() const { return processSortBy_; }
    void setProcessSortBy(const QString& sortBy);
    bool processSortDesc() const { return processSortDesc_; }
    void setProcessSortDesc(bool desc);
    QVariantMap selectedProcessDetails() const { return selectedProcessDetails_; }
    QString lastActionMessage() const { return lastActionMessage_; }
    bool lastActionSuccess() const { return lastActionSuccess_; }

    bool servicesLoading() const { return servicesLoading_; }
    QVariantList systemServices() const { return servicesSnapshot_.systemServices; }
    QVariantList userServices() const { return servicesSnapshot_.userServices; }
    QVariantList startupEntries() const { return servicesSnapshot_.startupEntries; }
    QVariantMap bootTiming() const { return servicesSnapshot_.bootTiming; }
    int failedServiceCount() const { return servicesSnapshot_.failedCount; }
    QString serviceLogText() const { return serviceLogText_; }

    bool auditRunning() const { return auditRunning_; }
    QVariantMap currentAuditReport() const { return currentAuditReport_; }
    QVariantList savedReports() const { return savedReports_; }
    QVariantMap reportComparison() const { return reportComparison_; }

    int updateIntervalMs() const { return updateIntervalMs_; }
    void setUpdateIntervalMs(int ms);
    int historyCapacity() const { return historyCapacity_; }
    void setHistoryCapacity(int cap);
    QString defaultSection() const { return defaultSection_; }
    void setDefaultSection(const QString& section);
    int reportRetentionCount() const { return reportRetentionCount_; }
    void setReportRetentionCount(int count);
    bool lightweightMode() const { return lightweightMode_; }
    void setLightweightMode(bool enabled);

    bool isTimerRunning() const { return pollTimer_.isActive(); }

    Q_INVOKABLE void refreshNow();
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void inspectProcess(qint64 pid);
    Q_INVOKABLE bool endProcess(qint64 pid);
    Q_INVOKABLE bool forceTerminateProcess(qint64 pid);

    Q_INVOKABLE void refreshServices();
    Q_INVOKABLE void loadServiceLog(const QString& unitName, bool userScope);

    Q_INVOKABLE void startAudit();
    Q_INVOKABLE void cancelAudit();
    Q_INVOKABLE void refreshReports();
    Q_INVOKABLE void openReport(const QString& reportId);
    Q_INVOKABLE bool deleteReport(const QString& reportId);
    Q_INVOKABLE QString exportReportText(const QString& reportId);
    Q_INVOKABLE QString exportReportHtml(const QString& reportId);
    Q_INVOKABLE void compareReports(const QString& baselineId, const QString& currentId);
    Q_INVOKABLE void resetSettingsToDefaults();

signals:
    void activeChanged();
    void activeSectionChanged();
    void pausedChanged();
    void metricsUpdated();
    void processesUpdated();
    void processFilterChanged();
    void processSearchChanged();
    void processSortChanged();
    void selectedProcessChanged();
    void lastActionChanged();
    void servicesUpdated();
    void serviceLogUpdated();
    void auditStateChanged();
    void reportsUpdated();
    void settingsChanged();

private slots:
    void onPollTick();

private:
    void loadSettings();
    void saveSettings();
    void refreshProcessesInternal();
    AudioAuditContext buildAudioContext() const;

    SystemMetricsProvider metrics_;
    ProcessManager processManager_;
    ResourceHistoryManager history_;
    SystemAuditEngine auditEngine_;
    os::audio::AudioManager* audioManager_ = nullptr;

    QTimer pollTimer_;
    QElapsedTimer sampleClock_;
    bool active_ = false;
    QString activeSection_ = QStringLiteral("overview");

    QVariantMap overview_;
    QVariantList processes_;
    QString processFilter_ = QStringLiteral("all");
    QString processSearch_;
    QString processSortBy_ = QStringLiteral("cpu");
    bool processSortDesc_ = true;
    QVariantMap selectedProcessDetails_;
    QString lastActionMessage_;
    bool lastActionSuccess_ = true;

    bool servicesLoadedOnce_ = false;
    bool servicesLoading_ = false;
    ServiceStartupSnapshot servicesSnapshot_;
    QString serviceLogText_;
    QFutureWatcher<ServiceStartupSnapshot> servicesWatcher_;

    bool auditRunning_ = false;
    std::shared_ptr<std::atomic_bool> auditCancelFlag_;
    QFutureWatcher<AuditRunOutput> auditWatcher_;
    QVariantMap currentAuditReport_;
    QVariantList savedReports_;
    QVariantMap reportComparison_;

    int updateIntervalMs_ = 2000;
    int historyCapacity_ = 120;
    QString defaultSection_ = QStringLiteral("overview");
    int reportRetentionCount_ = 20;
    bool lightweightMode_ = false;
};

} // namespace os::sysmon
