#pragma once

#include <QString>
#include <QVariantList>
#include <QVariantMap>

namespace os::sysmon {

struct ServiceStartupSnapshot {
    QVariantList systemServices;
    QVariantList userServices;
    QVariantList startupEntries;
    QVariantMap bootTiming;
    int failedCount = 0;
    QString errorMessage;
};

class ServiceStartupMonitor {
public:
    ServiceStartupMonitor() = default;

    ServiceStartupSnapshot collectAll();
    QString fetchServiceLog(const QString& unitName, bool userScope);

    static bool isValidUnitName(const QString& unitName);
    static QVariantList parseSystemctlListUnits(const QString& output, bool userScope);
    static QVariantMap parseSystemdAnalyzeTime(const QString& output);
    static QVariantList scanAutostartDirectories(const QStringList& dirs);
};

} // namespace os::sysmon
