import QtQuick
import QtWebEngine

/**
 * @brief Full Qt6 WebEngineView host for JavaScript, CSS, HTTPS, and streaming downloads.
 * Loaded dynamically by BrowserWindow.qml only when OS_HAS_WEBENGINE=1.
 */
Item {
    id: weRoot

    property string currentUrl: ""
    property string currentTitle: "New Tab"
    property bool loading: false
    property int loadProgress: 0
    property string errorText: ""
    readonly property bool canGoBack: webView.canGoBack
    readonly property bool canGoForward: webView.canGoForward

    function navigateTo(url) {
        errorText = ""
        webView.url = url
    }

    function goBack() {
        if (webView.canGoBack) webView.goBack()
    }

    function goForward() {
        if (webView.canGoForward) webView.goForward()
    }

    function reload() {
        if (webView.loading) {
            webView.stop()
        } else {
            webView.reload()
        }
    }

    function stop() {
        webView.stop()
    }

    WebEngineView {
        id: webView
        anchors.fill: parent
        settings.javascriptEnabled: true
        settings.localStorageEnabled: true
        settings.dnsPrefetchEnabled: true
        settings.fullScreenSupportEnabled: false

        Component.onCompleted: {
            profile.httpUserAgent = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
            profile.persistentCookiesPolicy = WebEngineProfile.AllowPersistentCookies
        }

        onUrlChanged: weRoot.currentUrl = url.toString()
        onTitleChanged: weRoot.currentTitle = title.length > 0 ? title : url.toString()
        onJavaScriptConsoleMessage: function(level, message, lineNumber, sourceID) {
            if (level >= WebEngineView.WarningMessageLevel) {
                browserController.logWebEngineError(sourceID + ":" + lineNumber, message)
            }
        }
        onCertificateError: function(error) {
            error.rejectCertificate()
            weRoot.errorText = "SSL Certificate Error: " + error.description
            browserController.logWebEngineError("SSL", error.description)
        }
        onLoadingChanged: function(loadRequest) {
            weRoot.loading = (loadRequest.status === WebEngineView.LoadStartedStatus)
            if (loadRequest.status === WebEngineView.LoadFailedStatus) {
                weRoot.errorText = loadRequest.errorString.length > 0
                                   ? loadRequest.errorString
                                   : ("Failed to load " + loadRequest.url.toString())
            } else if (loadRequest.status === WebEngineView.LoadSucceededStatus) {
                weRoot.errorText = ""
            }
        }
        onLoadProgressChanged: weRoot.loadProgress = loadProgress

        onNewWindowRequested: function(request) {
            weRoot.navigateTo(request.requestedUrl.toString())
        }

        profile.onDownloadRequested: function(download) {
            var info = browserController.prepareDownloadTarget(download.downloadFileName)
            if (!info || !info.downloadDir) {
                download.cancel()
                return
            }
            download.downloadDirectory = info.downloadDir
            download.downloadFileName = info.fileName
            var dlId = browserController.registerExternalDownload(
                        info.fileName, download.url.toString(), info.targetPath)

            download.receivedBytesChanged.connect(function() {
                browserController.updateExternalDownload(dlId, download.receivedBytes, download.totalBytes)
            })
            download.stateChanged.connect(function() {
                if (download.state === WebEngineDownloadRequest.DownloadCompleted) {
                    browserController.finishExternalDownload(dlId, true, "")
                } else if (download.state === WebEngineDownloadRequest.DownloadCancelled) {
                    browserController.finishExternalDownload(dlId, false, "Cancelled")
                } else if (download.state === WebEngineDownloadRequest.DownloadInterrupted) {
                    browserController.finishExternalDownload(dlId, false, download.interruptReasonString)
                }
            })
            download.accept()
        }
    }
}
