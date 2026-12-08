#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QTimer>

namespace os::shell {

/**
 * @brief Reads real Linux battery state and hardware telemetry from /sys/class/power_supply.
 */
class BatteryMonitor : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool available READ available NOTIFY batteryChanged)
    Q_PROPERTY(int percentage READ percentage NOTIFY batteryChanged)
    Q_PROPERTY(QString status READ status NOTIFY batteryChanged)
    Q_PROPERTY(bool charging READ charging NOTIFY batteryChanged)
    Q_PROPERTY(bool full READ full NOTIFY batteryChanged)
    Q_PROPERTY(QString manufacturer READ manufacturer NOTIFY batteryChanged)
    Q_PROPERTY(QString modelName READ modelName NOTIFY batteryChanged)
    Q_PROPERTY(QString technology READ technology NOTIFY batteryChanged)
    Q_PROPERTY(QString healthSummary READ healthSummary NOTIFY batteryChanged)
    Q_PROPERTY(QString powerDrawText READ powerDrawText NOTIFY batteryChanged)
    Q_PROPERTY(int cycleCount READ cycleCount NOTIFY batteryChanged)

public:
    explicit BatteryMonitor(QObject* parent = nullptr);

    void setSysfsRootForTesting(const QString& rootDir);

    bool available() const { return available_; }
    int percentage() const { return percentage_; }
    QString status() const { return status_; }
    bool charging() const { return charging_; }
    bool full() const { return full_; }
    QString manufacturer() const { return manufacturer_; }
    QString modelName() const { return modelName_; }
    QString technology() const { return technology_; }
    QString healthSummary() const { return healthSummary_; }
    QString powerDrawText() const { return powerDrawText_; }
    int cycleCount() const { return cycleCount_; }

    Q_INVOKABLE void refresh();

signals:
    void batteryChanged();
    void chargingStarted();
    void chargingStopped();

private:
    QString sysfsRoot_;
    QFileSystemWatcher watcher_;
    QTimer pollTimer_;

    bool available_ = false;
    int percentage_ = 0;
    QString status_ = QStringLiteral("Unavailable");
    bool charging_ = false;
    bool full_ = false;
    QString manufacturer_;
    QString modelName_;
    QString technology_;
    QString healthSummary_;
    QString powerDrawText_;
    int cycleCount_ = -1;
};

} // namespace os::shell
