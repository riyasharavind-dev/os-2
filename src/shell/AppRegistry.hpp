#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <memory>
#include <vector>

namespace os::shell {

struct AppEntry {
    QString id;
    QString name;
    QString description;
    QString categories;
    QString iconUrl;
    QString execCommand;
    QString internalId;
    QString registrationPath;
};

/**
 * @brief Abstract application discovery backend interface.
 *
 * Allows replacing Linux .desktop discovery with an independent OS registry later.
 */
class IAppDiscoveryBackend {
public:
    virtual ~IAppDiscoveryBackend() = default;
    virtual QStringList watchedDirectories() const = 0;
    virtual std::vector<AppEntry> discover() const = 0;
};

/**
 * @brief Centralized dynamic application registry and launcher.
 */
class AppRegistry : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList apps READ apps NOTIFY appsChanged)

public:
    explicit AppRegistry(QObject* parent = nullptr);

    QVariantList apps() const { return apps_; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool launch(const QString& execCommand) const;
    Q_INVOKABLE bool launchEntry(const QVariantMap& entry);
    Q_INVOKABLE QString iconUrlForApp(const QString& appId) const;

signals:
    void appsChanged();
    void internalAppRequested(const QString& internalId);

private:
    void syncWatcher(const std::vector<AppEntry>& entries);

    std::unique_ptr<IAppDiscoveryBackend> backend_;
    QFileSystemWatcher watcher_;
    QTimer fallbackTimer_;
    QVariantList apps_;
};

} // namespace os::shell
