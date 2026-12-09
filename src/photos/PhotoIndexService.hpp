#pragma once

#include <QFileSystemWatcher>
#include <QFutureWatcher>
#include <QObject>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

namespace os::photos {

struct PhotoEntry {
    QString filePath;
    QString fileName;
    QString folderPath;
    QString folderName;
    QString format;
    int width = 0;
    int height = 0;
    qint64 fileSizeBytes = 0;
    qint64 modifiedMs = 0;
    bool animated = false;
    bool favourite = false;
    QString dateGroup;
};

/**
 * @brief Background image discovery, caching, chronological grouping, album,
 *        and persistent favourites service for the Photos application.
 */
class PhotoIndexService : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool scanning READ scanning NOTIFY scanningChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY indexChanged)
    Q_PROPERTY(QVariantList photos READ photos NOTIFY indexChanged)
    Q_PROPERTY(QVariantList albums READ albums NOTIFY indexChanged)
    Q_PROPERTY(QVariantList recentPhotos READ recentPhotos NOTIFY indexChanged)
    Q_PROPERTY(QVariantList favouritePhotos READ favouritePhotos NOTIFY indexChanged)
    Q_PROPERTY(QStringList customFolders READ customFolders NOTIFY foldersChanged)

public:
    explicit PhotoIndexService(QObject* parent = nullptr);
    ~PhotoIndexService() override;

    void setHomeRootForTesting(const QString& rootDir);
    void setSettingsPathForTesting(const QString& path);
    void setCacheDirForTesting(const QString& dir);

    bool scanning() const { return scanning_; }
    int totalCount() const { return static_cast<int>(entries_.size()); }
    QVariantList photos() const;
    QVariantList albums() const { return albumsVariant_; }
    QVariantList recentPhotos() const { return recentVariant_; }
    QVariantList favouritePhotos() const { return favouritesVariant_; }
    QStringList customFolders() const { return customFolders_; }

    Q_INVOKABLE void scanAsync();
    Q_INVOKABLE void scanNow();
    Q_INVOKABLE bool addCustomFolder(const QString& folderPath);
    Q_INVOKABLE void removeCustomFolder(const QString& folderPath);
    Q_INVOKABLE bool isFavourite(const QString& filePath) const;
    Q_INVOKABLE void setFavourite(const QString& filePath, bool fav);
    Q_INVOKABLE void toggleFavourite(const QString& filePath);
    Q_INVOKABLE QVariantList filterPhotos(const QString& section,
                                          const QString& albumPath,
                                          const QString& query) const;

signals:
    void scanningChanged();
    void indexChanged();
    void foldersChanged();

private:
    QStringList approvedScanRoots() const;
    static bool isExcludedDirName(const QString& name);
    static QString computeDateGroup(qint64 modifiedMs, const QDate& today);
    static QVariantMap entryToVariant(const PhotoEntry& e);

    void loadPreferences();
    void savePreferences() const;
    void loadCachedIndex();
    void saveCachedIndex() const;
    void applyScanResults(const QList<PhotoEntry>& nextEntries, const QStringList& watchedDirs);
    void rebuildDerivedLists();

    QString homeRoot_;
    QString settingsPath_;
    QString cacheDir_;
    QStringList customFolders_;
    QSet<QString> favouritePaths_;

    QList<PhotoEntry> entries_;
    QVariantList photosVariant_;
    QVariantList albumsVariant_;
    QVariantList recentVariant_;
    QVariantList favouritesVariant_;

    bool scanning_ = false;
    QFileSystemWatcher watcher_;
    QTimer rescanDebounce_;
    QFutureWatcher<QPair<QList<PhotoEntry>, QStringList>>* scanWatcher_ = nullptr;
};

} // namespace os::photos
