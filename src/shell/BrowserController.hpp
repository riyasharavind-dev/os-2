#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>

#include <memory>
#include <vector>

class QFile;
class QNetworkReply;

namespace os::shell {

class FileIndexService;
class FilesController;

/**
 * @brief Native multi-tab HTTP/HTTPS browser controller with centralized XDG Downloads
 *        streaming and smart FileIndexService integration.
 */
class BrowserController : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantList tabs READ tabs NOTIFY tabsChanged)
    Q_PROPERTY(int activeTabIndex READ activeTabIndex NOTIFY tabsChanged)
    Q_PROPERTY(QString currentUrl READ currentUrl NOTIFY activeTabChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY activeTabChanged)
    Q_PROPERTY(bool currentLoading READ currentLoading NOTIFY activeTabChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY activeTabChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY activeTabChanged)
    Q_PROPERTY(QString currentText READ currentText NOTIFY activeTabChanged)
    Q_PROPERTY(QVariantList currentLinks READ currentLinks NOTIFY activeTabChanged)
    Q_PROPERTY(QString currentError READ currentError NOTIFY activeTabChanged)
    Q_PROPERTY(QVariantList downloads READ downloads NOTIFY downloadsChanged)
    Q_PROPERTY(bool webEngineEnabled READ webEngineEnabled CONSTANT)
    Q_PROPERTY(QString searchEngine READ searchEngine WRITE setSearchEngine NOTIFY searchEngineChanged)
    Q_PROPERTY(bool privateMode READ privateMode WRITE setPrivateMode NOTIFY privateModeChanged)

public:
    explicit BrowserController(FileIndexService* fileIndex,
                               FilesController* filesController = nullptr,
                               QObject* parent = nullptr);
    ~BrowserController() override;

    bool webEngineEnabled() const;
    QString searchEngine() const { return searchEngine_; }
    void setSearchEngine(const QString& engine);
    bool privateMode() const { return privateMode_; }
    void setPrivateMode(bool enabled);

    QVariantList tabs() const;
    int activeTabIndex() const { return activeTabIndex_; }
    QString currentUrl() const;
    QString currentTitle() const;
    bool currentLoading() const;
    bool canGoBack() const;
    bool canGoForward() const;
    QString currentText() const;
    QVariantList currentLinks() const;
    QString currentError() const;
    QVariantList downloads() const;

    Q_INVOKABLE int newTab(const QString& url = QString());
    Q_INVOKABLE void closeTab(int index);
    Q_INVOKABLE void selectTab(int index);
    Q_INVOKABLE void navigate(const QString& input);
    Q_INVOKABLE void goBack();
    Q_INVOKABLE void goForward();
    Q_INVOKABLE void reload();
    Q_INVOKABLE void goHome();
    Q_INVOKABLE void downloadUrl(const QString& url);
    Q_INVOKABLE void cancelDownload(int downloadId);
    Q_INVOKABLE void openDownload(int downloadId);
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE QString resolveNavigationTarget(const QString& input) const;
    Q_INVOKABLE QVariantMap prepareDownloadTarget(const QString& suggestedName) const;
    Q_INVOKABLE int registerExternalDownload(const QString& fileName,
                                               const QString& url,
                                               const QString& targetPath);
    Q_INVOKABLE void updateExternalDownload(int downloadId, qint64 received, qint64 total);
    Q_INVOKABLE void setExternalDownloadPaused(int downloadId, bool paused);
    Q_INVOKABLE void finishExternalDownload(int downloadId, bool success, const QString& errorText);
    Q_INVOKABLE void logWebEngineError(const QString& source, const QString& message) const;

    static bool isDirectUrl(const QString& input);
    static QString buildSearchUrl(const QString& query,
                                  const QString& engine = QStringLiteral("google"));
    static QString normalizeInputToUrl(const QString& input);

signals:
    void tabsChanged();
    void activeTabChanged();
    void downloadsChanged();
    void searchEngineChanged();
    void privateModeChanged();
    void clearBrowserDataRequested();

private:
    struct TabState {
        int id = 0;
        QString title = QStringLiteral("New Tab");
        QString url;
        bool loading = false;
        QStringList backStack;
        QStringList forwardStack;
        QString textContent;
        QVariantList links;
        QString errorText;
        QNetworkReply* activeReply = nullptr;
    };

    struct DownloadItem {
        int id = 0;
        QString fileName;
        QString url;
        QString partPath;
        QString targetPath;
        QString category;
        qint64 bytesReceived = 0;
        qint64 bytesTotal = 0;
        double progress = 0.0;
        QString status = QStringLiteral("downloading");
        QString errorText;
        QNetworkReply* reply = nullptr;
        std::unique_ptr<QFile> file;
    };

    void loadUrlInTab(int tabIndex, const QString& url, bool pushHistory);
    void parseHtmlIntoTab(TabState& tab, const QUrl& baseUrl, const QByteArray& htmlBytes);
    void startDownloadFromReply(QNetworkReply* reply, const QString& suggestedName);
    static bool isDownloadableContentType(const QString& contentType, const QString& contentDisp);

    FileIndexService* fileIndex_ = nullptr;
    FilesController* filesController_ = nullptr;
    QNetworkAccessManager networkManager_;
    QString searchEngine_ = QStringLiteral("google");
    bool privateMode_ = false;
    std::vector<TabState> tabs_;
    std::vector<DownloadItem> downloads_;
    int activeTabIndex_ = 0;
    int nextTabId_ = 1;
    int nextDownloadId_ = 1;
};

} // namespace os::shell
