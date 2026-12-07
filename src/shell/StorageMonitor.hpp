#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>

namespace os::shell {

/**
 * @brief Dynamically discovers mounted Linux storage volumes and removable drives.
 *
 * Exposes user-friendly volume labels, total/used/free capacities, and usage ratios
 * without exposing raw kernel device paths as primary names.
 */
class StorageMonitor : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList volumes READ volumes NOTIFY volumesChanged)

public:
    explicit StorageMonitor(QObject* parent = nullptr);

    QVariantList volumes() const { return volumes_; }

    Q_INVOKABLE void refresh();

signals:
    void volumesChanged();

private:
    QFileSystemWatcher watcher_;
    QTimer pollTimer_;
    QVariantList volumes_;
};

} // namespace os::shell
