#include "BrowserController.hpp"
#include "FileIndexService.hpp"
#include "FilesController.hpp"
#include "StorageMonitor.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTextStream>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::shell::BrowserController;
using os::shell::FileIndexService;
using os::shell::FilesController;
using os::shell::StorageMonitor;

namespace {

void createDummyFile(const QString& path, const QByteArray& content) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile f(path);
    CHECK(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
    CHECK(f.write(content) == content.size());
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    FileIndexService index;
    index.setHomeRootForTesting(tempDir.path());

    const QString dlDir = index.downloadsDir();
    const QString vidDir = index.categoryDir(QStringLiteral("videos"));
    const QString musDir = index.categoryDir(QStringLiteral("music"));
    const QString docDir = index.categoryDir(QStringLiteral("documents"));
    const QString picDir = index.categoryDir(QStringLiteral("pictures"));
    CHECK(QDir().mkpath(dlDir));
    CHECK(QDir().mkpath(vidDir));

    // 1. Single physical file in Downloads appears in Videos without copying
    const QString moviePath = QDir(dlDir).filePath(QStringLiteral("movie.mp4"));
    createDummyFile(moviePath, QByteArray(1024, 'M'));

    // Incomplete .part and .crdownload downloads must NOT be indexed
    createDummyFile(QDir(dlDir).filePath(QStringLiteral("partial.mp4.part")), QByteArray("incomplete"));
    createDummyFile(QDir(dlDir).filePath(QStringLiteral("Unconfirmed 123.crdownload")), QByteArray("incomplete"));

    // Other categorized files in Downloads
    createDummyFile(QDir(dlDir).filePath(QStringLiteral("song.mp3")), QByteArray("audio"));
    createDummyFile(QDir(dlDir).filePath(QStringLiteral("guide.pdf")), QByteArray("pdf"));
    createDummyFile(QDir(dlDir).filePath(QStringLiteral("photo.png")), QByteArray("png"));
    createDummyFile(QDir(dlDir).filePath(QStringLiteral("archive.zip")), QByteArray("zip"));

    const QVariantList dlEntries = index.entriesForCategory(QStringLiteral("downloads"));
    CHECK(dlEntries.size() == 5); // excludes partial.mp4.part

    const QVariantList vidEntries = index.entriesForCategory(QStringLiteral("videos"));
    CHECK(vidEntries.size() == 1);
    CHECK(vidEntries.first().toMap().value(QStringLiteral("path")).toString() == moviePath);
    CHECK(QDir(vidDir).entryList(QDir::Files).isEmpty()); // zero physical copy in Videos/

    CHECK(index.entriesForCategory(QStringLiteral("music")).size() == 1);
    CHECK(index.entriesForCategory(QStringLiteral("documents")).size() == 1);
    CHECK(index.entriesForCategory(QStringLiteral("pictures")).size() == 1);
    CHECK(!QDir(musDir).exists()); // no extra dirs created
    CHECK(!QDir(docDir).exists());
    CHECK(!QDir(picDir).exists());

    // 2. Duplicate filenames in different directories are both preserved
    const QString vid2Path = QDir(vidDir).filePath(QStringLiteral("movie.mp4"));
    createDummyFile(vid2Path, QByteArray("second"));
    CHECK(index.entriesForCategory(QStringLiteral("videos")).size() == 2);

    // 3. Unique download naming never silently overwrites
    const QString uniquePath = FileIndexService::uniqueFilePath(dlDir, QStringLiteral("movie.mp4"));
    CHECK(uniquePath != moviePath);
    CHECK(QFileInfo(uniquePath).fileName() == QStringLiteral("movie (1).mp4"));

    // 4. FilesController integration: deleting movie.mp4 removes it from both Downloads and Videos
    StorageMonitor storage;
    FilesController files(&storage, &index);
    files.setHomeRootForTesting(tempDir.path());
    files.selectSection(QStringLiteral("videos"));
    CHECK(files.entries().size() == 2);
    CHECK(files.deleteItems({moviePath}));
    CHECK(index.entriesForCategory(QStringLiteral("videos")).size() == 1);
    CHECK(index.entriesForCategory(QStringLiteral("downloads")).size() == 4);

    // 5. BrowserController tabs, URL detection, Google default search, privacy, and download guards
    BrowserController browser(&index, &files);
    CHECK(browser.tabs().size() == 1);
    CHECK(browser.searchEngine() == QStringLiteral("google"));
    CHECK(!browser.privateMode());
    browser.setPrivateMode(true);
    CHECK(browser.privateMode());
    browser.setPrivateMode(false);

    browser.newTab();
    CHECK(browser.tabs().size() == 2);
    browser.closeTab(1);
    CHECK(browser.tabs().size() == 1);

    CHECK(BrowserController::isDirectUrl(QStringLiteral("example.com")));
    CHECK(BrowserController::isDirectUrl(QStringLiteral("https://youtube.com")));
    CHECK(BrowserController::isDirectUrl(QStringLiteral("https://example.com/path")));
    CHECK(BrowserController::isDirectUrl(QStringLiteral("example.com/docs/guide")));
    CHECK(BrowserController::isDirectUrl(QStringLiteral("localhost:8080")));
    CHECK(BrowserController::isDirectUrl(QStringLiteral("192.168.1.1")));
    CHECK(BrowserController::isDirectUrl(QStringLiteral("127.0.0.1:8080")));
    CHECK(!BrowserController::isDirectUrl(QStringLiteral("999.999.999.999")));
    CHECK(!BrowserController::isDirectUrl(QStringLiteral("youtube")));
    CHECK(!BrowserController::isDirectUrl(QStringLiteral("best laptops")));
    CHECK(!BrowserController::isDirectUrl(QStringLiteral("c++ qt6 & cmake")));

    CHECK(BrowserController::normalizeInputToUrl(QStringLiteral("example.com")) == QStringLiteral("https://example.com"));
    CHECK(BrowserController::normalizeInputToUrl(QStringLiteral("192.168.1.1")) == QStringLiteral("http://192.168.1.1"));
    CHECK(BrowserController::normalizeInputToUrl(QStringLiteral("youtube")) == QStringLiteral("https://www.google.com/search?q=youtube"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("youtube")) == QStringLiteral("https://www.google.com/search?q=youtube"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("best laptops")) == QStringLiteral("https://www.google.com/search?q=best%20laptops"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("https://youtube.com")) == QStringLiteral("https://youtube.com"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("https://www.youtube.com")) == QStringLiteral("https://www.youtube.com"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("example.com")) == QStringLiteral("https://example.com"));
#if defined(OS_HAS_WEBENGINE) && OS_HAS_WEBENGINE
    CHECK(browser.webEngineEnabled());
#else
    CHECK(!browser.webEngineEnabled());
#endif

    const QString ddgUrl = BrowserController::buildSearchUrl(QStringLiteral("c++ qt6 & cmake"), QStringLiteral("duckduckgo"));
    CHECK(ddgUrl.startsWith(QStringLiteral("https://duckduckgo.com/?q=")));
    CHECK(ddgUrl.contains(QStringLiteral("%26")));
    CHECK(BrowserController::buildSearchUrl(QStringLiteral("test"), QStringLiteral("google")) == QStringLiteral("https://www.google.com/search?q=test"));
    CHECK(BrowserController::buildSearchUrl(QStringLiteral("test"), QStringLiteral("bing")) == QStringLiteral("https://www.bing.com/search?q=test"));

    browser.setSearchEngine(QStringLiteral("duckduckgo"));
    CHECK(browser.searchEngine() == QStringLiteral("duckduckgo"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("youtube")) == QStringLiteral("https://duckduckgo.com/?q=youtube"));
    CHECK(browser.resolveNavigationTarget(QStringLiteral("linux kernel")) == QStringLiteral("https://duckduckgo.com/?q=linux%20kernel"));
    CHECK(!browser.resolveNavigationTarget(QStringLiteral("linux kernel")).contains(QStringLiteral("wikipedia.org/w/api.php")));
    browser.setSearchEngine(QStringLiteral("google"));

    // Search queries and search URLs must never trigger download.bin
    browser.downloadUrl(QStringLiteral("youtube"));
    browser.downloadUrl(QStringLiteral("https://www.google.com/search?q=youtube"));
    browser.downloadUrl(QStringLiteral("https://duckduckgo.com/?q=youtube"));
    CHECK(browser.downloads().isEmpty());

    const QVariantMap dlTarget = browser.prepareDownloadTarget(QStringLiteral("report.pdf"));
    CHECK(dlTarget.value(QStringLiteral("fileName")).toString() == QStringLiteral("report.pdf"));
    const int dlId = browser.registerExternalDownload(
        QStringLiteral("report.pdf"),
        QStringLiteral("https://example.com/report.pdf"),
        dlTarget.value(QStringLiteral("targetPath")).toString());
    CHECK(browser.downloads().size() == 1);
    browser.updateExternalDownload(dlId, 50, 100);
    browser.setExternalDownloadPaused(dlId, true);
    CHECK(browser.downloads().first().toMap().value(QStringLiteral("status")).toString() == QStringLiteral("paused"));
    browser.setExternalDownloadPaused(dlId, false);
    CHECK(browser.downloads().first().toMap().value(QStringLiteral("status")).toString() == QStringLiteral("downloading"));
    browser.finishExternalDownload(dlId, true, QString());
    CHECK(browser.downloads().first().toMap().value(QStringLiteral("status")).toString() == QStringLiteral("completed"));
    browser.clearHistory();

    std::cout << "test_browser_and_index: all assertions passed\n";
    return 0;
}
