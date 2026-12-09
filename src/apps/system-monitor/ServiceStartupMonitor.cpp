#include "ServiceStartupMonitor.hpp"

#include <QDir>
#include <QFile>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

namespace os::sysmon {

namespace {

QString runCommandCapture(const QString& program, const QStringList& args, int timeoutMs = 4000, int* exitCodeOut = nullptr) {
    QProcess proc;
    proc.setProcessChannelMode(QProcess::MergedChannels);
    proc.start(program, args);
    if (!proc.waitForStarted(1500)) {
        if (exitCodeOut) *exitCodeOut = -1;
        return {};
    }
    if (!proc.waitForFinished(timeoutMs)) {
        proc.kill();
        proc.waitForFinished(500);
        if (exitCodeOut) *exitCodeOut = -1;
        return {};
    }
    if (exitCodeOut) {
        *exitCodeOut = proc.exitCode();
    }
    return QString::fromUtf8(proc.readAll());
}

} // namespace

bool ServiceStartupMonitor::isValidUnitName(const QString& unitName) {
    static const QRegularExpression kUnitRe(QStringLiteral("^[a-zA-Z0-9@_.:-]+$"));
    return !unitName.isEmpty() && unitName.size() <= 160 && kUnitRe.match(unitName).hasMatch();
}

QVariantList ServiceStartupMonitor::parseSystemctlListUnits(const QString& output, bool userScope) {
    QVariantList units;
    const QStringList lines = output.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString& rawLine : lines) {
        const QString line = rawLine.trimmed();
        if (line.isEmpty()) {
            continue;
        }
        const QStringList cols = line.split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        if (cols.size() < 4) {
            continue;
        }
        const QString unit = cols.at(0);
        if (!unit.endsWith(QStringLiteral(".service"))) {
            continue;
        }
        const QString load = cols.at(1);
        const QString active = cols.at(2);
        const QString sub = cols.at(3);
        const QString desc = cols.mid(4).join(QLatin1Char(' '));
        const bool failed = (active == QStringLiteral("failed") || sub == QStringLiteral("failed"));

        units.append(QVariantMap{
            {QStringLiteral("unit"), unit},
            {QStringLiteral("load"), load},
            {QStringLiteral("active"), active},
            {QStringLiteral("sub"), sub},
            {QStringLiteral("failed"), failed},
            {QStringLiteral("scope"), userScope ? QStringLiteral("user") : QStringLiteral("system")},
            {QStringLiteral("description"), desc.isEmpty() ? unit : desc}
        });
    }
    return units;
}

QVariantMap ServiceStartupMonitor::parseSystemdAnalyzeTime(const QString& output) {
    QVariantMap out;
    const QString trimmed = output.trimmed();
    if (trimmed.isEmpty()) {
        out.insert(QStringLiteral("available"), false);
        out.insert(QStringLiteral("summary"), QStringLiteral("Unavailable"));
        return out;
    }
    out.insert(QStringLiteral("available"), true);
    out.insert(QStringLiteral("summary"), trimmed.section(QLatin1Char('\n'), 0, 0).trimmed());
    return out;
}

QVariantList ServiceStartupMonitor::scanAutostartDirectories(const QStringList& dirs) {
    QVariantList items;
    for (const QString& dirPath : dirs) {
        QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name);
        for (const QString& fileName : files) {
            QFile f(dir.filePath(fileName));
            if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
                continue;
            }
            QString name = fileName;
            QString execCmd;
            bool hidden = false;
            const QString content = QString::fromUtf8(f.readAll());
            for (const QString& line : content.split(QLatin1Char('\n'))) {
                if (line.startsWith(QStringLiteral("Name="))) name = line.mid(5).trimmed();
                else if (line.startsWith(QStringLiteral("Exec="))) execCmd = line.mid(5).trimmed();
                else if (line.startsWith(QStringLiteral("Hidden=true"))) hidden = true;
            }
            items.append(QVariantMap{
                {QStringLiteral("name"), name},
                {QStringLiteral("file"), fileName},
                {QStringLiteral("exec"), execCmd.isEmpty() ? QStringLiteral("Unavailable") : execCmd},
                {QStringLiteral("enabled"), !hidden},
                {QStringLiteral("sourceDir"), dirPath}
            });
        }
    }
    return items;
}

ServiceStartupSnapshot ServiceStartupMonitor::collectAll() {
    ServiceStartupSnapshot snap;
#ifndef Q_OS_LINUX
    snap.bootTiming = QVariantMap{
        {QStringLiteral("available"), false},
        {QStringLiteral("summary"), QStringLiteral("Unavailable (Linux systemd required)")}
    };
    snap.errorMessage = QStringLiteral("systemd service inspection is only available on Linux.");
    return snap;
#else
    int sysCode = -1;
    const QString sysOut = runCommandCapture(
        QStringLiteral("systemctl"),
        {QStringLiteral("list-units"), QStringLiteral("--type=service"), QStringLiteral("--all"),
         QStringLiteral("--no-pager"), QStringLiteral("--no-legend"), QStringLiteral("--plain")},
        4000, &sysCode);
    if (sysCode == 0) {
        snap.systemServices = parseSystemctlListUnits(sysOut, false);
    } else {
        snap.errorMessage = QStringLiteral("systemctl unavailable or returned exit code %1").arg(sysCode);
    }

    int userCode = -1;
    const QString userOut = runCommandCapture(
        QStringLiteral("systemctl"),
        {QStringLiteral("--user"), QStringLiteral("list-units"), QStringLiteral("--type=service"), QStringLiteral("--all"),
         QStringLiteral("--no-pager"), QStringLiteral("--no-legend"), QStringLiteral("--plain")},
        4000, &userCode);
    if (userCode == 0) {
        snap.userServices = parseSystemctlListUnits(userOut, true);
    }

    for (const QVariant& v : snap.systemServices) {
        if (v.toMap().value(QStringLiteral("failed")).toBool()) ++snap.failedCount;
    }
    for (const QVariant& v : snap.userServices) {
        if (v.toMap().value(QStringLiteral("failed")).toBool()) ++snap.failedCount;
    }

    int analyzeCode = -1;
    const QString analyzeOut = runCommandCapture(QStringLiteral("systemd-analyze"), {QStringLiteral("time")}, 3000, &analyzeCode);
    snap.bootTiming = (analyzeCode == 0)
        ? parseSystemdAnalyzeTime(analyzeOut)
        : QVariantMap{{QStringLiteral("available"), false}, {QStringLiteral("summary"), QStringLiteral("Unavailable")}};

    QStringList autostartDirs = {
        QStringLiteral("/etc/xdg/autostart"),
        QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart")
    };
    snap.startupEntries = scanAutostartDirectories(autostartDirs);
    return snap;
#endif
}

QString ServiceStartupMonitor::fetchServiceLog(const QString& unitName, bool userScope) {
    if (!isValidUnitName(unitName)) {
        return QStringLiteral("Invalid systemd unit name.");
    }
#ifndef Q_OS_LINUX
    Q_UNUSED(userScope);
    return QStringLiteral("Service logs are only available on Linux.");
#else
    QStringList args = {QStringLiteral("-u"), unitName, QStringLiteral("-n"), QStringLiteral("40"), QStringLiteral("--no-pager")};
    if (userScope) {
        args.prepend(QStringLiteral("--user"));
    }
    int code = -1;
    const QString out = runCommandCapture(QStringLiteral("journalctl"), args, 3000, &code);
    if (code != 0 && out.trimmed().isEmpty()) {
        return QStringLiteral("Unavailable (journalctl returned code %1 or insufficient permissions).").arg(code);
    }
    return out.trimmed().isEmpty() ? QStringLiteral("No recent journal entries for %1.").arg(unitName) : out.trimmed();
#endif
}

} // namespace os::sysmon
