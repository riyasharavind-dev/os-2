#pragma once

#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <atomic>
#include <memory>

namespace os::sysmon {

struct AudioAuditContext {
    bool available = false;
    bool hardwareDetected = false;
    bool serverAvailable = false;
    bool pipewireActive = false;
    bool wireplumberActive = false;
    bool pulseCompatActive = false;
    QString statusText;
};

struct AuditRunOutput {
    bool cancelled = false;
    QVariantMap report;
};

class SystemAuditEngine {
public:
    explicit SystemAuditEngine(const QString& reportsDir = QString());

    void setReportsDirectory(const QString& dir);
    QString reportsDirectory() const { return reportsDir_; }

    AuditRunOutput runAudit(const std::shared_ptr<std::atomic_bool>& cancelFlag,
                            const AudioAuditContext& audioCtx,
                            int retentionLimit = 20) const;

    QVariantList listSavedReports() const;
    QVariantMap loadReport(const QString& reportId) const;
    bool deleteReport(const QString& reportId) const;
    QString exportReportText(const QString& reportId) const;
    QString exportReportHtml(const QString& reportId) const;
    QVariantMap compareReports(const QString& baselineId, const QString& currentId) const;

    // Pure helper for deterministic tests
    static QVariantList evaluateDiagnostics(const QVariantMap& overview,
                                            int failedServiceCount,
                                            const AudioAuditContext& audioCtx,
                                            bool runningAsRoot);

private:
    void enforceRetention(int retentionLimit) const;
    static QVariantMap makeFinding(const QString& id,
                                   const QString& category,
                                   const QString& title,
                                   const QString& severity,
                                   const QString& confidence,
                                   const QString& summary,
                                   const QString& evidence,
                                   const QString& rootCause,
                                   const QString& recommendation);

    QString reportsDir_;
};

} // namespace os::sysmon
