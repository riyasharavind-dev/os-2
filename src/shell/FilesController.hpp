#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>

namespace os::shell {

class StorageMonitor;

/**
 * @brief Filesystem browsing controller for the Files application.
 */
class FilesController : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString activeSection READ activeSection NOTIFY stateChanged)
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY stateChanged)
    Q_PROPERTY(QString sectionTitle READ sectionTitle NOTIFY stateChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY stateChanged)
    Q_PROPERTY(bool canGoUp READ canGoUp NOTIFY stateChanged)
    Q_PROPERTY(bool directoryMissing READ directoryMissing NOTIFY stateChanged)
    Q_PROPERTY(QVariantList entries READ entries NOTIFY stateChanged)
    Q_PROPERTY(QVariantList quickLocations READ quickLocations NOTIFY stateChanged)

public:
    explicit FilesController(StorageMonitor* storageMonitor, QObject* parent = nullptr);

    QString activeSection() const { return activeSection_; }
    QString currentPath() const { return currentPath_; }
    QString sectionTitle() const { return sectionTitle_; }
    bool canGoBack() const { return !history_.isEmpty(); }
    bool canGoUp() const;
    bool directoryMissing() const { return directoryMissing_; }
    QVariantList entries() const { return entries_; }
    QVariantList quickLocations() const;

    Q_INVOKABLE void selectSection(const QString& sectionId);
    Q_INVOKABLE void openPath(const QString& path);
    Q_INVOKABLE void goBack();
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void refresh();

signals:
    void stateChanged();

private:
    QString resolveSectionPath(const QString& sectionId) const;
    QString titleForSection(const QString& sectionId) const;
    void loadDirectory(const QString& path);

    StorageMonitor* storageMonitor_ = nullptr;
    QString activeSection_ = "home";
    QString currentPath_;
    QString sectionTitle_ = "Home";
    bool directoryMissing_ = false;
    QStringList history_;
    QVariantList entries_;
};

} // namespace os::shell
