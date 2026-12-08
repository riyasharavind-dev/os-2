#include "BrowserController.hpp"
#include "FileIndexService.hpp"
#include "FilesController.hpp"
#include "os/common/Logger.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QUrlQuery>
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

void BrowserController::setPrivateMode(bool enabled) {
    if (privateMode_ == enabled) {
        return;
    }
    privateMode_ = enabled;
    emit privateModeChanged();
}

void BrowserController::clearHistory() {
    for (auto& tab : tabs_) {
        tab.backStack.clear();
        tab.forwardStack.clear();
    }
    emit activeTabChanged();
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
    return buildSearchUrl(trimmed, searchEngine_);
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
    return buildSearchUrl(trimmed, QStringLiteral("google"));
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

    QString fetchUrl = url;
    if (url.startsWith(QStringLiteral("https://duckduckgo.com/?q="), Qt::CaseInsensitive)) {
        fetchUrl = QStringLiteral("https://html.duckduckgo.com/html/?q=") + url.mid(26);
    }

    QNetworkRequest req{QUrl{fetchUrl}};
    req.setRawHeader("User-Agent",
                     "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
                     "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36");
    req.setRawHeader("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8");
    req.setRawHeader("Accept-Language", "en-US,en;q=0.9");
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
            const int httpStatus = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            const QByteArray data = reply->readAll();
            const bool isSearchPage =
                t.url.startsWith(QStringLiteral("https://www.google.com/search?"), Qt::CaseInsensitive) ||
                t.url.startsWith(QStringLiteral("https://duckduckgo.com/?q="), Qt::CaseInsensitive) ||
                t.url.startsWith(QStringLiteral("https://www.bing.com/search?"), Qt::CaseInsensitive);
            if (!isSearchPage) {
                t.url = reply->url().toString();
            }
            parseHtmlIntoTab(t, reply->url(), data);
            if (isSearchPage && (httpStatus == 202 || httpStatus == 429 || t.links.isEmpty())) {
                t.errorText = QStringLiteral(
                    "Search engine returned HTTP %1 with no renderable results in lightweight HTTP mode. "
                    "Install qt6-webengine-dev and qml6-module-qtwebengine-quick and rebuild for full Search & JavaScript rendering.")
                                  .arg(httpStatus);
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

    // Extract clickable links (with DuckDuckGo uddg unwrap & snippet extraction)
    tab.links.clear();
    QRegularExpression ddgSnippetRe(
        QStringLiteral("class=[\"'][^\"']*result__snippet[^\"']*[\"'][^>]*>(.*?)</(?:a|div|span)>"),
        QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    QStringList snippets;
    auto sit = ddgSnippetRe.globalMatch(html);
    while (sit.hasNext()) {
        QString s = sit.next().captured(1);
        s.remove(QRegularExpression(QStringLiteral("<[^>]+>")));
        snippets.append(decodeHtmlEntities(s.simplified()));
    }

    QRegularExpression linkRe(QStringLiteral("<a\\s+([^>]*)href=[\"']([^\"']+)[\"']([^>]*)>(.*?)</a>"),
                              QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    auto it = linkRe.globalMatch(html);
    int ddgIdx = 0;
    while (it.hasNext() && tab.links.size() < 60) {
        const auto m = it.next();
        const QString attrs = m.captured(1) + QStringLiteral(" ") + m.captured(3);
        const QString rawHref = decodeHtmlEntities(m.captured(2).trimmed());
        if (rawHref.isEmpty() || rawHref.startsWith('#') || rawHref.startsWith(QStringLiteral("javascript:"))) {
            continue;
        }
        QUrl resolved = baseUrl.resolved(QUrl(rawHref));
        if (!resolved.isValid() || (resolved.scheme() != QStringLiteral("http") && resolved.scheme() != QStringLiteral("https"))) {
            continue;
        }
        const QUrlQuery query(resolved);
        if (query.hasQueryItem(QStringLiteral("uddg"))) {
            const QUrl unwrapped(QUrl::fromPercentEncoding(query.queryItemValue(QStringLiteral("uddg")).toUtf8()));
            if (unwrapped.isValid() && (unwrapped.scheme() == QStringLiteral("http") || unwrapped.scheme() == QStringLiteral("https"))) {
                resolved = unwrapped;
            }
        }
        QString label = m.captured(4);
        label.remove(QRegularExpression(QStringLiteral("<[^>]+>")));
        label = decodeHtmlEntities(label.simplified());
        if (label.isEmpty()) {
            label = resolved.toString();
        }
        QString desc;
        if (attrs.contains(QStringLiteral("result__a"), Qt::CaseInsensitive) && ddgIdx < snippets.size()) {
            desc = snippets[ddgIdx++];
        }
        QVariantMap linkMap;
        linkMap.insert(QStringLiteral("label"), label);
        linkMap.insert(QStringLiteral("url"), resolved.toString());
        linkMap.insert(QStringLiteral("description"), desc);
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
    const QString trimmed = url.trimmed();
    if (trimmed.isEmpty() || !isDirectUrl(trimmed)) {
        return;
    }
    const QString normalized = normalizeInputToUrl(trimmed);
    if (normalized.isEmpty()) {
        return;
    }
    const QUrl parsed(normalized);
    const QString host = parsed.host().toLower();
    const QString path = parsed.path().toLower();
    if ((host.contains(QStringLiteral("google.")) && path == QStringLiteral("/search")) ||
        (host.contains(QStringLiteral("duckduckgo.com")) && parsed.query().contains(QStringLiteral("q="))) ||
        (host.contains(QStringLiteral("bing.com")) && path == QStringLiteral("/search"))) {
        return;
    }
    QNetworkRequest req{parsed};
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

void BrowserController::setExternalDownloadPaused(int downloadId, bool paused) {
    for (auto& d : downloads_) {
        if (d.id == downloadId &&
            (d.status == QStringLiteral("downloading") || d.status == QStringLiteral("paused"))) {
            d.status = paused ? QStringLiteral("paused") : QStringLiteral("downloading");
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

void BrowserController::logWebEngineError(const QString& source, const QString& message) const {
    common::Logger::warn("BrowserWebEngine", source.toStdString() + ": " + message.toStdString());
}

} // namespace os::shell
