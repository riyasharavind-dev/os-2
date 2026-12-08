#include "BrowserController.hpp"
#include "FileIndexService.hpp"
#include "FilesController.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QVariantMap>

#include <algorithm>

namespace os::shell {

namespace {

QString decodeHtmlEntities(QString text) {
    text.replace(QStringLiteral("&amp;"), QStringLiteral("&"));
    text.replace(QStringLiteral("&lt;"), QStringLiteral("<"));
    text.replace(QStringLiteral("&gt;"), QStringLiteral(">"));
    text.replace(QStringLiteral("&quot;"), QStringLiteral("\""));
    text.replace(QStringLiteral("&#39;"), QStringLiteral("'"));
    text.replace(QStringLiteral("&nbsp;"), QStringLiteral(" "));
    return text;
}

QString sanitizeFileName(QString name) {
    name = QFileInfo(name).fileName().trimmed();
    name.replace('/', '_');
    name.replace('\\', '_');
    if (name.isEmpty() || name == QStringLiteral(".") || name == QStringLiteral("..")) {
        return QStringLiteral("download.bin");
    }
    return name;
}

} // namespace

BrowserController::BrowserController(FileIndexService* fileIndex,
                                     FilesController* filesController,
                                     QObject* parent)
    : QObject(parent),
      fileIndex_(fileIndex),
      filesController_(filesController) {
    newTab();
}

BrowserController::~BrowserController() {
    for (auto& tab : tabs_) {
        if (tab.activeReply) {
            tab.activeReply->abort();
            tab.activeReply->deleteLater();
            tab.activeReply = nullptr;
        }
    }
    for (auto& dl : downloads_) {
        if (dl.reply) {
            dl.reply->abort();
            dl.reply->deleteLater();
            dl.reply = nullptr;
        }
        if (dl.file) {
            dl.file->close();
            dl.file->remove();
        }
    }
}

QVariantList BrowserController::tabs() const {
    QVariantList list;
    for (const auto& t : tabs_) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), t.id);
        m.insert(QStringLiteral("title"), t.title);
        m.insert(QStringLiteral("url"), t.url);
        m.insert(QStringLiteral("loading"), t.loading);
        list.append(m);
    }
    return list;
}

QString BrowserController::currentUrl() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? tabs_[static_cast<size_t>(activeTabIndex_)].url
               : QString();
}

QString BrowserController::currentTitle() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? tabs_[static_cast<size_t>(activeTabIndex_)].title
               : QStringLiteral("Browser");
}

bool BrowserController::currentLoading() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? tabs_[static_cast<size_t>(activeTabIndex_)].loading
               : false;
}

bool BrowserController::canGoBack() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? !tabs_[static_cast<size_t>(activeTabIndex_)].backStack.isEmpty()
               : false;
}

bool BrowserController::canGoForward() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? !tabs_[static_cast<size_t>(activeTabIndex_)].forwardStack.isEmpty()
               : false;
}

QString BrowserController::currentText() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? tabs_[static_cast<size_t>(activeTabIndex_)].textContent
               : QString();
}

QVariantList BrowserController::currentLinks() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? tabs_[static_cast<size_t>(activeTabIndex_)].links
               : QVariantList();
}

QString BrowserController::currentError() const {
    return (activeTabIndex_ >= 0 && activeTabIndex_ < static_cast<int>(tabs_.size()))
               ? tabs_[static_cast<size_t>(activeTabIndex_)].errorText
               : QString();
}

QVariantList BrowserController::downloads() const {
    QVariantList list;
    for (auto it = downloads_.rbegin(); it != downloads_.rend(); ++it) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), it->id);
        m.insert(QStringLiteral("fileName"), it->fileName);
        m.insert(QStringLiteral("url"), it->url);
        m.insert(QStringLiteral("targetPath"), it->targetPath);
        m.insert(QStringLiteral("category"), it->category);
        m.insert(QStringLiteral("bytesReceived"), it->bytesReceived);
        m.insert(QStringLiteral("bytesTotal"), it->bytesTotal);
        m.insert(QStringLiteral("progress"), it->progress);
        m.insert(QStringLiteral("status"), it->status);
        m.insert(QStringLiteral("errorText"), it->errorText);
        list.append(m);
    }
    return list;
}

bool BrowserController::webEngineEnabled() const {
#if defined(OS_HAS_WEBENGINE) && OS_HAS_WEBENGINE
    return true;
#else
    return false;
#endif
}

void BrowserController::setSearchEngine(const QString& engine) {
    const QString norm = engine.trimmed().toLower();
    if (norm != QStringLiteral("duckduckgo") &&
        norm != QStringLiteral("google") &&
        norm != QStringLiteral("bing")) {
        return;
    }
    if (searchEngine_ == norm) {
        return;
    }
    searchEngine_ = norm;
    emit searchEngineChanged();
}

bool BrowserController::isDirectUrl(const QString& input) {
    const QString trimmed = input.trimmed();
    if (trimmed.isEmpty() || trimmed.contains(' ')) {
        return false;
    }
    if (trimmed.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive) ||
        trimmed.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive) ||
        trimmed.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
        return true;
    }
    if (trimmed.startsWith(QStringLiteral("localhost"), Qt::CaseInsensitive)) {
        return true;
    }
    static const QRegularExpression domainRe(
        QStringLiteral("^[a-zA-Z0-9-]+(\\.[a-zA-Z0-9-]+)+(:\\d+)?(/.*)?$"));
    return domainRe.match(trimmed).hasMatch();
}

QString BrowserController::buildSearchUrl(const QString& query, const QString& engine) {
    const QByteArray q = QUrl::toPercentEncoding(query.trimmed());
    if (engine == QStringLiteral("google")) {
        return QStringLiteral("https://www.google.com/search?q=") + QString::fromUtf8(q);
    }
    if (engine == QStringLiteral("bing")) {
        return QStringLiteral("https://www.bing.com/search?q=") + QString::fromUtf8(q);
    }
    return QStringLiteral("https://duckduckgo.com/?q=") + QString::fromUtf8(q);
}

QString BrowserController::resolveNavigationTarget(const QString& input) const {
    const QString trimmed = input.trimmed();
    if (trimmed.isEmpty()) {
        return QString();
    }
    if (isDirectUrl(trimmed)) {
        if (trimmed.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive) ||
            trimmed.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive) ||
            trimmed.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
            return trimmed;
        }
        const QString scheme = trimmed.startsWith(QStringLiteral("localhost"), Qt::CaseInsensitive)
                                   ? QStringLiteral("http://")
                                   : QStringLiteral("https://");
        return scheme + trimmed;
    }
    if (webEngineEnabled()) {
        return buildSearchUrl(trimmed, searchEngine_);
    }
    const QByteArray q = QUrl::toPercentEncoding(trimmed);
    return QStringLiteral("https://en.wikipedia.org/w/api.php?action=opensearch&search=") +
           QString::fromUtf8(q) + QStringLiteral("&limit=12&format=json");
}

QString BrowserController::normalizeInputToUrl(const QString& input) {
    const QString trimmed = input.trimmed();
    if (trimmed.isEmpty()) {
        return QString();
    }
    if (isDirectUrl(trimmed)) {
        if (trimmed.startsWith(QStringLiteral("http://"), Qt::CaseInsensitive) ||
            trimmed.startsWith(QStringLiteral("https://"), Qt::CaseInsensitive) ||
            trimmed.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive)) {
            return trimmed;
        }
        const QString scheme = trimmed.startsWith(QStringLiteral("localhost"), Qt::CaseInsensitive)
                                   ? QStringLiteral("http://")
                                   : QStringLiteral("https://");
        return scheme + trimmed;
    }
    return buildSearchUrl(trimmed, QStringLiteral("duckduckgo"));
}

int BrowserController::newTab(const QString& url) {
    TabState tab;
    tab.id = nextTabId_++;
    tab.title = QStringLiteral("New Tab");
    tabs_.push_back(std::move(tab));
    activeTabIndex_ = static_cast<int>(tabs_.size()) - 1;
    emit tabsChanged();
    emit activeTabChanged();
    if (!url.isEmpty()) {
        navigate(url);
    }
    return activeTabIndex_;
}

void BrowserController::closeTab(int index) {
    if (index < 0 || index >= static_cast<int>(tabs_.size())) {
        return;
    }
    if (tabs_[static_cast<size_t>(index)].activeReply) {
        tabs_[static_cast<size_t>(index)].activeReply->abort();
        tabs_[static_cast<size_t>(index)].activeReply->deleteLater();
    }
    tabs_.erase(tabs_.begin() + index);
    if (tabs_.empty()) {
        newTab();
        return;
    }
    if (activeTabIndex_ >= static_cast<int>(tabs_.size())) {
        activeTabIndex_ = static_cast<int>(tabs_.size()) - 1;
    }
    emit tabsChanged();
    emit activeTabChanged();
}

void BrowserController::selectTab(int index) {
    if (index < 0 || index >= static_cast<int>(tabs_.size()) || index == activeTabIndex_) {
        return;
    }
    activeTabIndex_ = index;
    emit tabsChanged();
    emit activeTabChanged();
}

void BrowserController::navigate(const QString& input) {
    const QString url = resolveNavigationTarget(input);
    if (url.isEmpty()) {
        goHome();
        return;
    }
    loadUrlInTab(activeTabIndex_, url, true);
}

void BrowserController::goBack() {
    if (!canGoBack()) {
        return;
    }
    auto& tab = tabs_[static_cast<size_t>(activeTabIndex_)];
    if (!tab.url.isEmpty()) {
        tab.forwardStack.append(tab.url);
    }
    const QString prev = tab.backStack.takeLast();
    loadUrlInTab(activeTabIndex_, prev, false);
}

void BrowserController::goForward() {
    if (!canGoForward()) {
        return;
    }
    auto& tab = tabs_[static_cast<size_t>(activeTabIndex_)];
    if (!tab.url.isEmpty()) {
        tab.backStack.append(tab.url);
    }
    const QString next = tab.forwardStack.takeLast();
    loadUrlInTab(activeTabIndex_, next, false);
}

void BrowserController::reload() {
    if (activeTabIndex_ < 0 || activeTabIndex_ >= static_cast<int>(tabs_.size())) {
        return;
    }
    const QString url = tabs_[static_cast<size_t>(activeTabIndex_)].url;
    if (!url.isEmpty()) {
        loadUrlInTab(activeTabIndex_, url, false);
    }
}

void BrowserController::goHome() {
    if (activeTabIndex_ < 0 || activeTabIndex_ >= static_cast<int>(tabs_.size())) {
        return;
    }
    auto& tab = tabs_[static_cast<size_t>(activeTabIndex_)];
    if (!tab.url.isEmpty()) {
        tab.backStack.append(tab.url);
        tab.forwardStack.clear();
    }
    tab.url.clear();
    tab.title = QStringLiteral("New Tab");
    tab.loading = false;
    tab.textContent.clear();
    tab.links.clear();
    tab.errorText.clear();
    emit tabsChanged();
    emit activeTabChanged();
}

bool BrowserController::isDownloadableContentType(const QString& contentType, const QString& contentDisp) {
    if (contentDisp.contains(QStringLiteral("attachment"), Qt::CaseInsensitive)) {
        return true;
    }
    const QString ct = contentType.toLower();
    if (ct.isEmpty() || ct.contains(QStringLiteral("text/html")) ||
        ct.contains(QStringLiteral("application/xhtml")) ||
        ct.contains(QStringLiteral("text/plain"))) {
        return false;
    }
    return ct.startsWith(QStringLiteral("video/")) ||
           ct.startsWith(QStringLiteral("audio/")) ||
           ct.startsWith(QStringLiteral("image/")) ||
           ct.contains(QStringLiteral("application/pdf")) ||
           ct.contains(QStringLiteral("application/zip")) ||
           ct.contains(QStringLiteral("application/octet-stream")) ||
           ct.contains(QStringLiteral("application/x-"));
}

void BrowserController::loadUrlInTab(int tabIndex, const QString& url, bool pushHistory) {
    if (tabIndex < 0 || tabIndex >= static_cast<int>(tabs_.size())) {
        return;
    }
    auto& tab = tabs_[static_cast<size_t>(tabIndex)];
    if (tab.activeReply) {
        tab.activeReply->abort();
        tab.activeReply->deleteLater();
        tab.activeReply = nullptr;
    }
    if (pushHistory && !tab.url.isEmpty() && tab.url != url) {
        tab.backStack.append(tab.url);
        tab.forwardStack.clear();
    }

    const int tabId = tab.id;
    tab.url = url;
    tab.loading = true;
    tab.errorText.clear();
    tab.title = QUrl(url).host().isEmpty() ? url : QUrl(url).host();
    emit tabsChanged();
    emit activeTabChanged();

    QNetworkRequest req{QUrl{url}};
    req.setRawHeader("User-Agent", "ProjectOS-Browser/1.0");
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    req.setTransferTimeout(20000);

    QNetworkReply* reply = networkManager_.get(req);
    tab.activeReply = reply;

    connect(reply, &QNetworkReply::metaDataChanged, this, [this, reply, tabId]() {
        const QString ct = reply->header(QNetworkRequest::ContentTypeHeader).toString();
        const QString cd = QString::fromUtf8(reply->rawHeader("Content-Disposition"));
        if (isDownloadableContentType(ct, cd)) {
            for (auto& t : tabs_) {
                if (t.id == tabId && t.activeReply == reply) {
                    t.activeReply = nullptr;
                    t.loading = false;
                    t.textContent = QStringLiteral("Download started in centralized Downloads folder.");
                    break;
                }
            }
            disconnect(reply, nullptr, this, nullptr);
            startDownloadFromReply(reply, QString());
            emit tabsChanged();
            emit activeTabChanged();
        }
    });

    connect(reply, &QNetworkReply::finished, this, [this, reply, tabId]() {
        reply->deleteLater();
        int foundIdx = -1;
        for (int i = 0; i < static_cast<int>(tabs_.size()); ++i) {
            if (tabs_[static_cast<size_t>(i)].id == tabId) {
                foundIdx = i;
                break;
            }
        }
        if (foundIdx < 0) {
            return;
        }
        auto& t = tabs_[static_cast<size_t>(foundIdx)];
        if (t.activeReply != reply) {
            return;
        }
        t.activeReply = nullptr;
        t.loading = false;

        if (reply->error() != QNetworkReply::NoError) {
            t.errorText = reply->errorString();
            t.textContent.clear();
            t.links.clear();
        } else {
            const QByteArray data = reply->readAll();
            t.url = reply->url().toString();
            const QString ct = reply->header(QNetworkRequest::ContentTypeHeader).toString().toLower();
            if (ct.contains(QStringLiteral("application/json")) || data.trimmed().startsWith('[')) {
                const QJsonDocument doc = QJsonDocument::fromJson(data);
                if (doc.isArray()) {
                    const QJsonArray arr = doc.array();
                    const QString queryStr = arr.size() > 0 ? arr[0].toString() : t.url;
                    t.title = QStringLiteral("Search: ") + queryStr;
                    t.links.clear();
                    QStringList lines;
                    lines << QStringLiteral("Search results for \"%1\":\n").arg(queryStr);
                    if (arr.size() >= 4) {
                        const QJsonArray titles = arr[1].toArray();
                        const QJsonArray descs = arr[2].toArray();
                        const QJsonArray urls = arr[3].toArray();
                        const int n = std::min({titles.size(), urls.size()});
                        for (int i = 0; i < n; ++i) {
                            const QString itemTitle = titles[i].toString();
                            const QString itemUrl = urls[i].toString();
                            const QString itemDesc = (i < descs.size()) ? descs[i].toString() : QString();
                            lines << QStringLiteral("• %1%2")
                                         .arg(itemTitle, itemDesc.isEmpty() ? QString() : (QStringLiteral(" — ") + itemDesc));
                            QVariantMap linkMap;
                            linkMap.insert(QStringLiteral("label"), itemTitle);
                            linkMap.insert(QStringLiteral("url"), itemUrl);
                            t.links.append(linkMap);
                        }
                    }
                    if (t.links.isEmpty()) {
                        lines << QStringLiteral("No direct encyclopedia results found.");
                    }
                    // Also offer direct website shortcut when searching a single keyword (e.g. "youtube")
                    const QString cleanWord = queryStr.trimmed().toLower();
                    if (!cleanWord.isEmpty() && !cleanWord.contains(' ')) {
                        QVariantMap direct;
                        direct.insert(QStringLiteral("label"), QStringLiteral("Open https://www.%1.com").arg(cleanWord));
                        direct.insert(QStringLiteral("url"), QStringLiteral("https://www.%1.com").arg(cleanWord));
                        t.links.prepend(direct);
                    }
                    t.textContent = lines.join('\n');
                } else {
                    parseHtmlIntoTab(t, reply->url(), data);
                }
            } else {
                parseHtmlIntoTab(t, reply->url(), data);
            }
        }
        emit tabsChanged();
        emit activeTabChanged();
    });
}

void BrowserController::parseHtmlIntoTab(TabState& tab, const QUrl& baseUrl, const QByteArray& htmlBytes) {
    QString html = QString::fromUtf8(htmlBytes);

    QRegularExpression titleRe(QStringLiteral("<title[^>]*>(.*?)</title>"),
                               QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    const auto tm = titleRe.match(html);
    if (tm.hasMatch()) {
        const QString cleanTitle = decodeHtmlEntities(tm.captured(1).simplified());
        if (!cleanTitle.isEmpty()) {
            tab.title = cleanTitle;
        }
    }

    // Extract clickable links
    tab.links.clear();
    QRegularExpression linkRe(QStringLiteral("<a\\s+[^>]*href=[\"']([^\"']+)[\"'][^>]*>(.*?)</a>"),
                              QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    auto it = linkRe.globalMatch(html);
    while (it.hasNext() && tab.links.size() < 60) {
        const auto m = it.next();
        const QString rawHref = m.captured(1).trimmed();
        if (rawHref.isEmpty() || rawHref.startsWith('#') || rawHref.startsWith(QStringLiteral("javascript:"))) {
            continue;
        }
        const QUrl resolved = baseUrl.resolved(QUrl(rawHref));
        if (!resolved.isValid() || (resolved.scheme() != QStringLiteral("http") && resolved.scheme() != QStringLiteral("https"))) {
            continue;
        }
        QString label = m.captured(2);
        label.remove(QRegularExpression(QStringLiteral("<[^>]+>")));
        label = decodeHtmlEntities(label.simplified());
        if (label.isEmpty()) {
            label = resolved.toString();
        }
        QVariantMap linkMap;
        linkMap.insert(QStringLiteral("label"), label);
        linkMap.insert(QStringLiteral("url"), resolved.toString());
        tab.links.append(linkMap);
    }

    // Strip scripts, styles, and tags for readable page text
    html.remove(QRegularExpression(QStringLiteral("<(script|style)[^>]*>.*?</\\1>"),
                                   QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption));
    html.replace(QRegularExpression(QStringLiteral("<(br|p|div|li|h[1-6]|tr)[^>]*>"),
                                    QRegularExpression::CaseInsensitiveOption),
                 QStringLiteral("\n"));
    html.remove(QRegularExpression(QStringLiteral("<[^>]+>")));
    html = decodeHtmlEntities(html);
    html.replace(QRegularExpression(QStringLiteral("[ \\t]+")), QStringLiteral(" "));
    html.replace(QRegularExpression(QStringLiteral("\\n{3,}")), QStringLiteral("\n\n"));
    tab.textContent = html.trimmed().left(16000);
}

void BrowserController::downloadUrl(const QString& url) {
    const QString normalized = normalizeInputToUrl(url);
    if (normalized.isEmpty()) {
        return;
    }
    QNetworkRequest req{QUrl{normalized}};
    req.setRawHeader("User-Agent", "ProjectOS-Browser/1.0");
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    QNetworkReply* reply = networkManager_.get(req);
    startDownloadFromReply(reply, QString());
}

void BrowserController::startDownloadFromReply(QNetworkReply* reply, const QString& suggestedName) {
    if (!reply || !fileIndex_) {
        if (reply) reply->deleteLater();
        return;
    }

    const QString dlDir = fileIndex_->downloadsDir();
    QDir().mkpath(dlDir);

    QString rawName = suggestedName;
    if (rawName.isEmpty()) {
        const QString cd = QString::fromUtf8(reply->rawHeader("Content-Disposition"));
        QRegularExpression cdRe(QStringLiteral("filename=\"?([^\";]+)\"?"), QRegularExpression::CaseInsensitiveOption);
        const auto m = cdRe.match(cd);
        if (m.hasMatch()) {
            rawName = m.captured(1);
        } else {
            rawName = QFileInfo(reply->url().path()).fileName();
        }
    }
    const QString cleanName = sanitizeFileName(rawName);
    const QString targetPath = FileIndexService::uniqueFilePath(dlDir, cleanName);
    const QString partPath = targetPath + QStringLiteral(".part");

    auto file = std::make_unique<QFile>(partPath);
    if (!file->open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        reply->abort();
        reply->deleteLater();
        DownloadItem failed;
        failed.id = nextDownloadId_++;
        failed.fileName = cleanName;
        failed.url = reply->url().toString();
        failed.status = QStringLiteral("failed");
        failed.errorText = QStringLiteral("Permission denied writing to Downloads.");
        downloads_.push_back(std::move(failed));
        emit downloadsChanged();
        return;
    }

    DownloadItem item;
    item.id = nextDownloadId_++;
    item.fileName = QFileInfo(targetPath).fileName();
    item.url = reply->url().toString();
    item.partPath = partPath;
    item.targetPath = targetPath;
    item.category = FileIndexService::categorizeFile(QFileInfo(targetPath));
    item.reply = reply;
    item.file = std::move(file);
    const int dlId = item.id;
    downloads_.push_back(std::move(item));
    emit downloadsChanged();

    connect(reply, &QNetworkReply::readyRead, this, [this, reply, dlId]() {
        for (auto& d : downloads_) {
            if (d.id == dlId && d.file && d.file->isOpen()) {
                d.file->write(reply->readAll());
                break;
            }
        }
    });

    connect(reply, &QNetworkReply::downloadProgress, this, [this, dlId](qint64 recvd, qint64 total) {
        for (auto& d : downloads_) {
            if (d.id == dlId) {
                d.bytesReceived = recvd;
                d.bytesTotal = total;
                d.progress = total > 0 ? std::clamp(static_cast<double>(recvd) / total, 0.0, 1.0) : 0.0;
                emit downloadsChanged();
                break;
            }
        }
    });

    connect(reply, &QNetworkReply::finished, this, [this, reply, dlId]() {
        reply->deleteLater();
        for (auto& d : downloads_) {
            if (d.id != dlId) continue;
            d.reply = nullptr;
            if (d.file) {
                if (reply->bytesAvailable() > 0) {
                    d.file->write(reply->readAll());
                }
                d.file->flush();
                d.file->close();
            }

            if (d.status == QStringLiteral("cancelled") || reply->error() != QNetworkReply::NoError) {
                QFile::remove(d.partPath);
                if (d.status != QStringLiteral("cancelled")) {
                    d.status = QStringLiteral("failed");
                    d.errorText = reply->errorString();
                }
            } else {
                if (QFile::rename(d.partPath, d.targetPath)) {
                    d.status = QStringLiteral("completed");
                    d.progress = 1.0;
                    if (fileIndex_) {
                        fileIndex_->refresh();
                    }
                } else {
                    QFile::remove(d.partPath);
                    d.status = QStringLiteral("failed");
                    d.errorText = QStringLiteral("Failed to finalize downloaded file.");
                }
            }
            emit downloadsChanged();
            break;
        }
    });
}

void BrowserController::cancelDownload(int downloadId) {
    for (auto& d : downloads_) {
        if (d.id == downloadId && d.status == QStringLiteral("downloading")) {
            d.status = QStringLiteral("cancelled");
            if (d.reply) {
                d.reply->abort();
            }
            emit downloadsChanged();
            break;
        }
    }
}

void BrowserController::openDownload(int downloadId) {
    for (const auto& d : downloads_) {
        if (d.id == downloadId && d.status == QStringLiteral("completed") && filesController_) {
            filesController_->openFile(d.targetPath);
            break;
        }
    }
}

QVariantMap BrowserController::prepareDownloadTarget(const QString& suggestedName) const {
    QVariantMap out;
    if (!fileIndex_) {
        return out;
    }
    const QString dlDir = fileIndex_->downloadsDir();
    QDir().mkpath(dlDir);
    const QString clean = sanitizeFileName(suggestedName);
    const QString targetPath = FileIndexService::uniqueFilePath(dlDir, clean);
    out.insert(QStringLiteral("downloadDir"), dlDir);
    out.insert(QStringLiteral("fileName"), QFileInfo(targetPath).fileName());
    out.insert(QStringLiteral("targetPath"), targetPath);
    return out;
}

int BrowserController::registerExternalDownload(const QString& fileName,
                                                const QString& url,
                                                const QString& targetPath) {
    DownloadItem item;
    item.id = nextDownloadId_++;
    item.fileName = fileName;
    item.url = url;
    item.targetPath = targetPath;
    item.category = FileIndexService::categorizeFile(QFileInfo(targetPath));
    item.status = QStringLiteral("downloading");
    downloads_.push_back(std::move(item));
    emit downloadsChanged();
    return downloads_.back().id;
}

void BrowserController::updateExternalDownload(int downloadId, qint64 received, qint64 total) {
    for (auto& d : downloads_) {
        if (d.id == downloadId) {
            d.bytesReceived = received;
            d.bytesTotal = total;
            d.progress = total > 0 ? std::clamp(static_cast<double>(received) / total, 0.0, 1.0) : 0.0;
            emit downloadsChanged();
            break;
        }
    }
}

void BrowserController::finishExternalDownload(int downloadId, bool success, const QString& errorText) {
    for (auto& d : downloads_) {
        if (d.id == downloadId) {
            if (success) {
                d.status = QStringLiteral("completed");
                d.progress = 1.0;
                if (fileIndex_) {
                    fileIndex_->refresh();
                }
            } else {
                d.status = QStringLiteral("failed");
                d.errorText = errorText;
            }
            emit downloadsChanged();
            break;
        }
    }
}

} // namespace os::shell
