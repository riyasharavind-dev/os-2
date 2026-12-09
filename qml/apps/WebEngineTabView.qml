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
    property bool privateMode: false
    property var activeDownloads: ({})
    property var defaultProfileRef: null
    readonly property bool canGoBack: webView.canGoBack
    readonly property bool canGoForward: webView.canGoForward

    signal permissionRequested(string securityOrigin, int feature)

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

    function clearBrowserData() {
        var prof = defaultProfileRef ? defaultProfileRef : webView.profile
        if (prof) {
            prof.clearHttpCache()
            prof.cookieStore().deleteAllCookies()
        }
    }

    function grantFeaturePermission(originUrl, feature, grant) {
        webView.grantFeaturePermission(
            originUrl,
            feature,
            grant ? WebEngineView.PermissionGrantedByUser : WebEngineView.PermissionDeniedByUser)
    }

    function pauseDownload(dlId) {
        var req = activeDownloads[dlId]
        if (req) {
            req.pause()
            browserController.setExternalDownloadPaused(dlId, true)
        }
    }

    function resumeDownload(dlId) {
        var req = activeDownloads[dlId]
        if (req) {
            req.resume()
            browserController.setExternalDownloadPaused(dlId, false)
        }
    }

    function cancelDownload(dlId) {
        var req = activeDownloads[dlId]
        if (req) {
            req.cancel()
        }
    }

    function handleDownloadRequested(download) {
        var info = browserController.prepareDownloadTarget(download.downloadFileName)
        if (!info || !info.downloadDir) {
            download.cancel()
            return
        }
        download.downloadDirectory = info.downloadDir
        download.downloadFileName = info.fileName
        var dlId = browserController.registerExternalDownload(
                    info.fileName, download.url.toString(), info.targetPath)
        activeDownloads[dlId] = download

        download.receivedBytesChanged.connect(function() {
            browserController.updateExternalDownload(dlId, download.receivedBytes, download.totalBytes)
        })
        download.stateChanged.connect(function() {
            if (download.state === WebEngineDownloadRequest.DownloadCompleted) {
                delete activeDownloads[dlId]
                browserController.finishExternalDownload(dlId, true, "")
            } else if (download.state === WebEngineDownloadRequest.DownloadCancelled) {
                delete activeDownloads[dlId]
                browserController.finishExternalDownload(dlId, false, "Cancelled")
            } else if (download.state === WebEngineDownloadRequest.DownloadInterrupted) {
                delete activeDownloads[dlId]
                browserController.finishExternalDownload(dlId, false, download.interruptReasonString)
            }
        })
        download.accept()
    }

    onPrivateModeChanged: {
        if (defaultProfileRef) {
            webView.profile = privateMode ? privateProfile : defaultProfileRef
        }
    }

    WebEngineProfile {
        id: privateProfile
        offTheRecord: true
        httpUserAgent: "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
        persistentCookiesPolicy: WebEngineProfile.NoPersistentCookies
        onDownloadRequested: function(download) { weRoot.handleDownloadRequested(download) }
    }

    WebEngineView {
        id: webView
        anchors.fill: parent
        settings.javascriptEnabled: true
        settings.localStorageEnabled: true
        settings.dnsPrefetchEnabled: true
        settings.playbackRequiresUserGesture: false
        settings.pluginsEnabled: true
        settings.fullScreenSupportEnabled: false

        Component.onCompleted: {
            defaultProfileRef = webView.profile
            defaultProfileRef.httpUserAgent = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
            defaultProfileRef.persistentCookiesPolicy = WebEngineProfile.AllowPersistentCookies
            if (!defaultProfileRef._osDownloadHooked) {
                defaultProfileRef._osDownloadHooked = true
                defaultProfileRef.downloadRequested.connect(weRoot.handleDownloadRequested)
            }
            if (weRoot.privateMode) {
                webView.profile = privateProfile
            }
        }

        onUrlChanged: weRoot.currentUrl = url.toString()
        onTitleChanged: {
            weRoot.currentTitle = title.length > 0 ? title : url.toString()
            if (recentlyAudible && typeof audioManager !== "undefined") {
                audioManager.setBrowserMediaSession(true, true, weRoot.currentTitle)
            }
        }
        onRecentlyAudibleChanged: {
            if (typeof audioManager === "undefined") return
            if (recentlyAudible) {
                audioManager.setBrowserMediaSession(true, true, weRoot.currentTitle)
            } else {
                audioManager.clearBrowserMediaSession()
            }
        }
        Component.onDestruction: {
            if (recentlyAudible && typeof audioManager !== "undefined") {
                audioManager.clearBrowserMediaSession()
            }
        }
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
        onFeaturePermissionRequested: function(securityOrigin, feature) {
            weRoot.permissionRequested(securityOrigin.toString(), feature)
        }
        onLoadingChanged: function(loadRequest) {
            weRoot.loading = (loadRequest.status === WebEngineView.LoadStartedStatus)
            if (loadRequest.status === WebEngineView.LoadFailedStatus) {
                weRoot.errorText = loadRequest.errorString.length > 0
                                   ? loadRequest.errorString
                                   : ("Failed to load " + loadRequest.url.toString())
                browserController.logWebEngineError("LoadFailed", weRoot.errorText + " (" + loadRequest.url.toString() + ")")
            } else if (loadRequest.status === WebEngineView.LoadSucceededStatus) {
                weRoot.errorText = ""
            }
        }
        onLoadProgressChanged: weRoot.loadProgress = loadProgress

        onNewWindowRequested: function(request) {
            weRoot.navigateTo(request.requestedUrl.toString())
        }
    }

    Connections {
        target: (typeof audioManager !== "undefined") ? audioManager : null
        function onBrowserMediaPlayPauseRequested() {
            if (webView.recentlyAudible) {
                webView.runJavaScript("document.querySelectorAll('video,audio').forEach(function(m){ if(m.paused) m.play(); else m.pause(); });")
            }
        }
    }
}
