#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QVariantList>

namespace os::shell {

/**
 * @brief Dynamically discovers installed Linux .desktop applications and launches them.
 *
 * Watches standard XDG application directories so newly installed or removed
 * applications appear/disappear automatically without restarting os-shell.
 */
class AppRegistry : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList apps READ apps NOTIFY appsChanged)

public:
    explicit AppRegistry(QObject* parent = nullptr);

    QVariantList apps() const { return apps_; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool launch(const QString& execCommand) const;

signals:
    void appsChanged();

private:
    void setupWatcher();

    QFileSystemWatcher watcher_;
    QVariantList apps_;
};

} // namespace os::shell
