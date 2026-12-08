#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>

namespace os::shell {

/**
 * @brief Dynamically discovers mounted Linux storage volumes, partitions, and USB drives,
 *        and supports safe unmounting/ejecting.
 */
class StorageMonitor : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList volumes READ volumes NOTIFY volumesChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY operationStatusChanged)
    Q_PROPERTY(QString lastStatus READ lastStatus NOTIFY operationStatusChanged)

public:
    explicit StorageMonitor(QObject* parent = nullptr);

    QVariantList volumes() const { return volumes_; }
    QString lastError() const { return lastError_; }
    QString lastStatus() const { return lastStatus_; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool ejectVolume(const QString& rootPath);

signals:
    void volumesChanged();
    void operationStatusChanged();

private:
    QFileSystemWatcher watcher_;
    QTimer pollTimer_;
    QVariantList volumes_;
    QString lastError_;
    QString lastStatus_;
};

} // namespace os::shell
