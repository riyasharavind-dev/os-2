#pragma once

#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>

namespace os::shell {

/**
 * @brief Centralized file index & smart categorization service.
 *
 * Indexes real files across the user's XDG directories (Downloads, Videos, Music,
 * Documents, Pictures, Desktop) without copying or duplicating physical files.
 * Incomplete ".part" download files are excluded from category views.
 */
class FileIndexService : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString downloadsDir READ downloadsDir NOTIFY indexChanged)

public:
    explicit FileIndexService(QObject* parent = nullptr);

    void setHomeRootForTesting(const QString& rootDir);

    QString downloadsDir() const;
    QString categoryDir(const QString& categoryId) const;
    QVariantList entriesForCategory(const QString& categoryId) const;

    static QString categorizeFile(const QFileInfo& fi);
    static QString uniqueFilePath(const QString& dirPath, const QString& fileName);

    Q_INVOKABLE void refresh();

signals:
    void indexChanged();

private:
    void rebuildWatches();

    QString homeRootOverride_;
    QFileSystemWatcher watcher_;
};

} // namespace os::shell
