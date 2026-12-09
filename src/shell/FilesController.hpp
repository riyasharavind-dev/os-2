#pragma once

#include <QFileInfo>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

namespace os::shell {

class FileIndexService;
class StorageMonitor;

/**
 * @brief Full filesystem browsing and file-operations controller for File Manager.
 */
class FilesController : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString activeSection READ activeSection NOTIFY stateChanged)
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY stateChanged)
    Q_PROPERTY(QString sectionTitle READ sectionTitle NOTIFY stateChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY stateChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY stateChanged)
    Q_PROPERTY(bool canGoUp READ canGoUp NOTIFY stateChanged)
    Q_PROPERTY(bool directoryMissing READ directoryMissing NOTIFY stateChanged)
    Q_PROPERTY(bool isTrash READ isTrash NOTIFY stateChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY stateChanged)
    Q_PROPERTY(QString sortField READ sortField WRITE setSortField NOTIFY stateChanged)
    Q_PROPERTY(bool sortAscending READ sortAscending WRITE setSortAscending NOTIFY stateChanged)
    Q_PROPERTY(QString viewMode READ viewMode WRITE setViewMode NOTIFY stateChanged)
    Q_PROPERTY(QVariantList entries READ entries NOTIFY stateChanged)
    Q_PROPERTY(QVariantList quickLocations READ quickLocations NOTIFY stateChanged)
    Q_PROPERTY(QStringList selectedPaths READ selectedPaths NOTIFY selectionChanged)
    Q_PROPERTY(bool hasClipboard READ hasClipboard NOTIFY clipboardChanged)
    Q_PROPERTY(bool clipboardIsCut READ clipboardIsCut NOTIFY clipboardChanged)
    Q_PROPERTY(int clipboardCount READ clipboardCount NOTIFY clipboardChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY feedbackChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY feedbackChanged)

public:
    explicit FilesController(StorageMonitor* storageMonitor,
                             FileIndexService* fileIndex = nullptr,
                             QObject* parent = nullptr);

    void setHomeRootForTesting(const QString& rootDir);

    QString activeSection() const { return activeSection_; }
    QString currentPath() const { return currentPath_; }
    QString sectionTitle() const { return sectionTitle_; }
    bool canGoBack() const { return !backHistory_.isEmpty(); }
    bool canGoForward() const { return !forwardHistory_.isEmpty(); }
    bool canGoUp() const;
    bool directoryMissing() const { return directoryMissing_; }
    bool isTrash() const { return activeSection_ == QStringLiteral("trash"); }
    QString searchQuery() const { return searchQuery_; }
    void setSearchQuery(const QString& query);
    QString sortField() const { return sortField_; }
    void setSortField(const QString& field);
    bool sortAscending() const { return sortAscending_; }
    void setSortAscending(bool asc);
    QString viewMode() const { return viewMode_; }
    void setViewMode(const QString& mode);
    QVariantList entries() const { return filteredEntries_; }
    QVariantList quickLocations() const;
    QStringList selectedPaths() const { return selectedPaths_; }
    bool hasClipboard() const { return !clipboardPaths_.isEmpty(); }
    bool clipboardIsCut() const { return clipboardIsCut_; }
    int clipboardCount() const { return clipboardPaths_.size(); }
    QString errorMessage() const { return errorMessage_; }
    QString statusMessage() const { return statusMessage_; }

    Q_INVOKABLE void selectSection(const QString& sectionId);
    Q_INVOKABLE void openPath(const QString& path);
    Q_INVOKABLE void goBack();
    Q_INVOKABLE void goForward();
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void refresh();

    // Selection
    Q_INVOKABLE void selectSingle(const QString& path);
    Q_INVOKABLE void toggleSelection(const QString& path);
    Q_INVOKABLE void selectRangeTo(const QString& path);
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE void selectAll();

    // File operations
    Q_INVOKABLE bool createFolder(const QString& name);
    Q_INVOKABLE bool renameItem(const QString& path, const QString& newName);
    Q_INVOKABLE void copyItems(const QStringList& paths);
    Q_INVOKABLE void cutItems(const QStringList& paths);
    Q_INVOKABLE bool pasteItems();
    Q_INVOKABLE bool deleteItems(const QStringList& paths);
    Q_INVOKABLE bool restoreFromTrash(const QStringList& paths);
    Q_INVOKABLE bool emptyTrash();
    Q_INVOKABLE bool moveItems(const QStringList& paths, const QString& targetDir);
    Q_INVOKABLE QVariantMap getProperties(const QString& path) const;
    Q_INVOKABLE bool openFile(const QString& path);
    Q_INVOKABLE bool openWith(const QString& path, const QString& command);
    Q_INVOKABLE void clearFeedback();

signals:
    void stateChanged();
    void selectionChanged();
    void clipboardChanged();
    void feedbackChanged();
    void openImageRequested(const QString& filePath);

private:
    struct NavState {
        QString section;
        QString path;
    };

    NavState currentNavState() const;
    void applyNavState(const NavState& state);
    QString resolveSectionPath(const QString& sectionId) const;
    QString trashFilesDir() const;
    QString trashInfoDir() const;
    QString titleForSection(const QString& sectionId) const;
    void loadDirectory(const QString& path);
    void rebuildFilteredEntries();
    void setError(const QString& msg);
    void setStatus(const QString& msg);
    static QString classifyFileType(const QFileInfo& fi);
    static QString uniqueDestPath(const QString& destDir, const QString& fileName);
    static bool copyRecursive(const QString& src, const QString& dst, QString* outError);
    static bool removeRecursive(const QString& path, QString* outError);

    StorageMonitor* storageMonitor_ = nullptr;
    FileIndexService* fileIndex_ = nullptr;
    QString homeRootOverride_;
    QString activeSection_ = QStringLiteral("home");
    QString currentPath_;
    QString sectionTitle_ = QStringLiteral("Home");
    bool directoryMissing_ = false;

    QString searchQuery_;
    QString sortField_ = QStringLiteral("name");
    bool sortAscending_ = true;
    QString viewMode_ = QStringLiteral("list");

    QList<NavState> backHistory_;
    QList<NavState> forwardHistory_;
    QVariantList allEntries_;
    QVariantList filteredEntries_;
    QStringList selectedPaths_;

    QStringList clipboardPaths_;
    bool clipboardIsCut_ = false;
    QString errorMessage_;
    QString statusMessage_;
};

} // namespace os::shell
