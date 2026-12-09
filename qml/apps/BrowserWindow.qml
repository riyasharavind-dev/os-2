import QtQuick
import QtQuick.Controls
import "../components"

/**
 * @brief Redesigned multi-tab OS Browser with New Tab page, shortcuts, and search widget.
 *        Based on the new UI design from D:\browser.
 */
Screen {
    id: browserRoot
    width: 920
    height: 580
    minWidth: 640
    minHeight: 400

    property bool downloadsOpen: false
    property bool settingsOpen: false
    property bool permissionPromptVisible: false
    property string pendingPermissionOrigin: ""
    property int pendingPermissionFeature: 0
    property int pendingPermissionTabIndex: -1

    readonly property var currentWebLoader: (browserController.webEngineEnabled &&
                                             browserController.activeTabIndex >= 0 &&
                                             browserController.activeTabIndex < webEngineRepeater.count)
                                            ? webEngineRepeater.itemAt(browserController.activeTabIndex)
                                            : null
    readonly property var currentWebItem: (currentWebLoader && currentWebLoader.status === Loader.Ready)
                                          ? currentWebLoader.item
                                          : null
    readonly property bool webEngineLoadError: browserController.webEngineEnabled && currentWebLoader && currentWebLoader.status === Loader.Error
    readonly property bool useWebEngine: currentWebItem !== null
    readonly property string activeUrl: useWebEngine ? currentWebItem.currentUrl : (browserController.webEngineEnabled ? "" : browserController.currentUrl)
    readonly property string activeTitle: useWebEngine ? currentWebItem.currentTitle : browserController.currentTitle
    readonly property bool activeLoading: useWebEngine ? currentWebItem.loading : (browserController.webEngineEnabled ? false : browserController.currentLoading)
    readonly property int activeLoadProgress: useWebEngine ? currentWebItem.loadProgress : 45
    readonly property bool activeCanGoBack: useWebEngine ? currentWebItem.canGoBack : browserController.canGoBack
    readonly property bool activeCanGoForward: useWebEngine ? currentWebItem.canGoForward : browserController.canGoForward
    readonly property string activeError: webEngineLoadError
                                          ? "Qt WebEngine QML module failed to load. Install qml6-module-qtwebengine-quick and restart os-shell."
                                          : (useWebEngine ? currentWebItem.errorText : browserController.currentError)

    windowTitle: (browserController.privateMode ? "[Private] " : "") + (activeTitle.length > 0 ? (activeTitle + " — Browser") : "Browser")

    function navigateActive(input) {
        var target = browserController.resolveNavigationTarget(input)
        if (browserController.webEngineEnabled) {
            if (!currentWebItem) return
            if (target.length === 0) {
                currentWebItem.navigateTo("")
            } else {
                currentWebItem.navigateTo(target)
            }
            return
        }
        if (target.length === 0) {
            browserController.goHome()
        } else {
            browserController.navigate(input)
        }
    }

    // New Tab page state
    property bool showNewTabPage: (browserRoot.activeUrl.length === 0 || browserRoot.activeUrl === "about:blank")

    Column {
        anchors.fill: parent
        spacing: 0

        // Tab Strip - Dark theme
        Rectangle {
            id: tabStrip
            width: parent.width
            height: 36
            color: "#1a1a1a"

            Row {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 4

                Repeater {
                    model: browserController.tabs

                    Rectangle {
                        width: Math.min(180, Math.max(110, (tabStrip.width - 60) / Math.max(1, browserController.tabs.length)))
                        height: 30
                        anchors.bottom: parent.bottom
                        radius: 6
                        readonly property bool isCurrent: index === browserController.activeTabIndex
                        color: isCurrent ? "#2d2d2d" : (tabMouse.containsMouse ? "#333333" : "transparent")

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 6

                            // Favicon placeholder
                            Rectangle {
                                width: 14; height: 14
                                radius: 3
                                color: "#4a4a4a"
                                Text {
                                    anchors.centerIn: parent
                                    text: "🌐"
                                    font.pixelSize: 8
                                    color: "#ffffff"
                                }
                            }

                            Text {
                                width: parent.width - 42
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.loading ? ("Loading... " + modelData.title) : modelData.title
                                color: "#e5e7eb"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 16; height: 16; radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: closeTabMouse.containsMouse ? "#555555" : "transparent"
                                Text { anchors.centerIn: parent; text: "×"; color: "#9ca3af"; font.pixelSize: 12 }
                                MouseArea {
                                    id: closeTabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: browserController.closeTab(index)
                                }
                            }
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: browserController.selectTab(index)
                        }
                    }
                }

                // New Tab button
                Rectangle {
                    width: 28; height: 28; radius: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: newTabMouse.containsMouse ? "#333333" : "transparent"
                    Text { anchors.centerIn: parent; text: "+"; color: "#e5e7eb"; font.pixelSize: 15; font.weight: Font.Medium }
                    MouseArea {
                        id: newTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserController.newTab()
                    }
                }
            }

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#333333" }
        }

        // Navigation & Address Bar - Dark theme
        Rectangle {
            id: navBar
            width: parent.width
            height: 44
            color: "#2d2d2d"

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: browserRoot.activeCanGoBack && backMouse.containsMouse ? "#3d3d3d" : "transparent"
                    opacity: browserRoot.activeCanGoBack ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "←"; color: "#e5e7eb"; font.pixelSize: 14 }
                    MouseArea {
                        id: backMouse; anchors.fill: parent; hoverEnabled: true; enabled: browserRoot.activeCanGoBack
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? browserRoot.currentWebItem.goBack() : browserController.goBack()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: browserRoot.activeCanGoForward && fwdMouse.containsMouse ? "#3d3d3d" : "transparent"
                    opacity: browserRoot.activeCanGoForward ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "→"; color: "#e5e7eb"; font.pixelSize: 14 }
                    MouseArea {
                        id: fwdMouse; anchors.fill: parent; hoverEnabled: true; enabled: browserRoot.activeCanGoForward
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? browserRoot.currentWebItem.goForward() : browserController.goForward()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: relMouse.containsMouse ? "#3d3d3d" : "transparent"
                    Text { anchors.centerIn: parent; text: browserRoot.activeLoading ? "×" : "↻"; color: "#e5e7eb"; font.pixelSize: 14 }
                    MouseArea {
                        id: relMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? browserRoot.currentWebItem.reload() : browserController.reload()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: homeMouse.containsMouse ? "#3d3d3d" : "transparent"
                    Text { anchors.centerIn: parent; text: "⌂"; color: "#e5e7eb"; font.pixelSize: 14 }
                    MouseArea {
                        id: homeMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? browserRoot.currentWebItem.navigateTo("about:blank") : browserController.goHome()
                    }
                }

                // Address / Search Field - Dark theme
                TextField {
                    id: urlField
                    width: Math.max(160, parent.width - 332)
                    height: 32
                    placeholderText: "Search with " + (browserController.searchEngine === "google" ? "Google" : (browserController.searchEngine === "duckduckgo" ? "DuckDuckGo" : "Bing")) + " or enter URL"
                    placeholderTextColor: "#9ca3af"
                    color: "#e5e7eb"
                    font.pixelSize: 13
                    leftPadding: 12
                    rightPadding: 12
                    selectByMouse: true
                    background: Rectangle {
                        radius: 16
                        color: browserController.privateMode ? "#1a1a2e" : "#1a1a1a"
                        border.width: 1
                        border.color: urlField.activeFocus ? "#0078d4" : (browserController.privateMode ? "#6366f1" : "#3d3d3d")
                    }
                    Keys.onReturnPressed: function(event) {
                        event.accepted = true
                        browserRoot.navigateActive(text)
                    }
                    Keys.onEnterPressed: function(event) {
                        event.accepted = true
                        browserRoot.navigateActive(text)
                    }

                    Connections {
                        target: browserRoot
                        function onActiveUrlChanged() {
                            if (!urlField.activeFocus) {
                                urlField.text = browserRoot.activeUrl
                            }
                        }
                    }
                }

                // Search Engine Switcher
                Rectangle {
                    width: 88; height: 28; radius: 6
                    color: engMouse.containsMouse ? "#3d3d3d" : "#1a1a1a"
                    border.width: 1; border.color: "#3d3d3d"
                    Text {
                        anchors.centerIn: parent
                        text: browserController.searchEngine === "google"
                              ? "Google"
                              : (browserController.searchEngine === "duckduckgo" ? "DuckDuckGo" : "Bing")
                        color: "#e5e7eb"; font.pixelSize: 11; font.weight: Font.Medium
                    }
                    MouseArea {
                        id: engMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (browserController.searchEngine === "google") browserController.searchEngine = "duckduckgo"
                            else if (browserController.searchEngine === "duckduckgo") browserController.searchEngine = "bing"
                            else browserController.searchEngine = "google"
                        }
                    }
                }

                // Downloads Drawer Toggle
                Rectangle {
                    width: 34; height: 28; radius: 6
                    color: browserRoot.downloadsOpen ? "#1a1a2e" : (dlBtnMouse.containsMouse ? "#3d3d3d" : "transparent")
                    Text { anchors.centerIn: parent; text: "⬇"; color: "#e5e7eb"; font.pixelSize: 13 }
                    MouseArea {
                        id: dlBtnMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            browserRoot.downloadsOpen = !browserRoot.downloadsOpen
                            if (browserRoot.downloadsOpen) browserRoot.settingsOpen = false
                        }
                    }
                }

                // Settings & Privacy Drawer Toggle
                Rectangle {
                    width: 34; height: 28; radius: 6
                    color: browserRoot.settingsOpen ? "#1a1a2e" : (cfgBtnMouse.containsMouse ? "#3d3d3d" : "transparent")
                    Text { anchors.centerIn: parent; text: "⚙"; color: "#e5e7eb"; font.pixelSize: 14 }
                    MouseArea {
                        id: cfgBtnMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            browserRoot.settingsOpen = !browserRoot.settingsOpen
                            if (browserRoot.settingsOpen) browserRoot.downloadsOpen = false
                        }
                    }
                }
            }

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#3d3d3d" }
        }

        // Main Content Area
        Item {
            id: contentArea
            width: (browserRoot.downloadsOpen || browserRoot.settingsOpen) ? (parent.width - 280) : parent.width
            height: parent.height - tabStrip.height - navBar.height

            // New Tab Page - Wallpaper + Shortcuts + Search Widget
            Item {
                id: newTabPage
                anchors.fill: parent
                visible: browserRoot.showNewTabPage && !browserRoot.activeLoading

                // Wallpaper background
                Image {
                    anchors.fill: parent
                    source: "qrc:/assets/wallpapers/default.jpg"
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                }

                // Overlay
                Rectangle {
                    anchors.fill: parent
                    color: "rgba(0, 0, 0, 0.3)"
                }

                // Settings icon (top-right)
                ToolButton {
                    text: "⚙"
                    implicitWidth: 40
                    implicitHeight: 40
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    toolTip: "Customize"
                    color: "#ffffff"
                    onClicked: {
                        browserRoot.settingsOpen = !browserRoot.settingsOpen
                    }
                }

                // Shortcuts row
                Item {
                    id: shortcutsContainer
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 60

                    GridLayout {
                        id: shortcutGrid
                        columns: 10
                        rowSpacing: 20
                        columnSpacing: 15

                        // Default shortcuts
                        ShortcutItem { url: "https://chat.openai.com"; title: "ChatGPT" }
                        ShortcutItem { url: "https://web.whatsapp.com"; title: "WhatsApp" }
                        ShortcutItem { url: "https://pinterest.com"; title: "Pinterest" }
                        ShortcutItem { url: "https://github.com"; title: "GitHub" }
                        ShortcutItem { url: "https://claude.ai"; title: "Claude" }
                        ShortcutItem { url: "https://mail.google.com"; title: "Inbox" }
                        ShortcutItem { url: "https://youtube.com"; title: "YouTube" }
                        ShortcutItem { url: "https://instagram.com"; title: "Instagram" }
                        ShortcutItem { url: "https://eventor.com"; title: "Eventor" }
                        ShortcutItem { url: "https://mail.google.com"; title: "Gmail" }

                        // Add site button
                        ShortcutItem { url: ""; title: "Add site"; isAddSite: true }

                        // LinkedIn
                        ShortcutItem { url: "https://linkedin.com"; title: "LinkedIn" }
                    }
                }

                // Search widget
                Item {
                    id: searchWidget
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: 490
                    height: 180

                    // Search container
                    Rectangle {
                        id: searchContainer
                        width: parent.width
                        height: 80
                        color: "#2b2b2b"
                        radius: 12
                        border.width: 0

                        // Shadow
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -4
                            color: "rgba(0, 0, 0, 0.5)"
                            radius: parent.radius + 4
                            z: -1
                        }

                        // Search input
                        Column {
                            anchors.centerIn: parent

                            // Main input
                            RowLayout {
                                width: searchContainer.width - 40
                                spacing: 10

                                TextField {
                                    id: startSearchField
                                    placeholderText: "Ask anything, find anything..."
                                    implicitWidth: parent.width - 100
                                    font.pixelSize: 18
                                    color: "#ffffff"
                                    selectByMouse: true
                                    clip: true

                                    onAccepted: {
                                        if (text.trim().length > 0) {
                                            var resolvedUrl = browserController.resolveNavigationTarget(text)
                                            if (resolvedUrl !== "") {
                                                browserRoot.navigateActive(resolvedUrl)
                                                text = ""
                                            }
                                        }
                                    }
                                }

                                // Search button
                                ToolButton {
                                    text: "⬆"
                                    implicitWidth: 40
                                    implicitHeight: 40
                                    color: "#ffffff"
                                    onClicked: {
                                        if (startSearchField.text.trim().length > 0) {
                                            var resolvedUrl = browserController.resolveNavigationTarget(startSearchField.text)
                                            if (resolvedUrl !== "") {
                                                browserRoot.navigateActive(resolvedUrl)
                                                startSearchField.text = ""
                                            }
                                        }
                                    }
                                }
                            }

                            // Bottom controls
                            RowLayout {
                                width: searchContainer.width - 40
                                spacing: 10

                                // Search engine icon
                                Rectangle {
                                    width: 24; height: 24
                                    radius: 4
                                    color: "#4a4a4a"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "🔍"
                                        font.pixelSize: 12
                                        color: "#ffffff"
                                    }
                                }

                                // Search engine selection
                                ComboBox {
                                    model: ["Google", "Bing", "DuckDuckGo"]
                                    implicitWidth: 120
                                    implicitHeight: 30
                                    font.pixelSize: 12
                                    editable: false
                                    color: "#ffffff"
                                    background: Rectangle {
                                        color: "#3c3c3c"
                                        radius: 4
                                    }
                                }

                                // Search action
                                ToolButton {
                                    text: "Search"
                                    implicitWidth: 80
                                    implicitHeight: 30
                                    color: "#ffffff"
                                    onClicked: {
                                        if (startSearchField.text.trim().length > 0) {
                                            var resolvedUrl = browserController.resolveNavigationTarget(startSearchField.text)
                                            if (resolvedUrl !== "") {
                                                browserRoot.navigateActive(resolvedUrl)
                                                startSearchField.text = ""
                                            }
                                        }
                                    }
                                }

                                Spacer { }
                            }
                        }
                    }

                    // Add site button (floating above search)
                    Rectangle {
                        id: addSiteButton
                        width: 40
                        height: 40
                        radius: 8
                        color: "#3c3c3c"
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: searchContainer.top
                        anchors.topMargin: -60

                        Text {
                            text: "+"
                            anchors.centerIn: parent
                            font.pixelSize: 24
                            color: "#ffffff"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursor: Qt.PointingHandCursor
                            onClicked: {
                                // Add site functionality - open dialog or add to model
                            }
                        }
                    }
                }

                // Instructions
                Text {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Browse the web and download files"
                    color: "#ffffff"
                    font.pixelSize: 14
                    opacity: 0.8
                }
            }

            // Web content (when not on new tab page)
            Item {
                id: webContent
                anchors.fill: parent
                visible: !browserRoot.showNewTabPage

                // Per-tab Qt WebEngine renderer
                Repeater {
                    id: webEngineRepeater
                    model: browserController.webEngineEnabled ? browserController.tabs.length : 0
                    delegate: Loader {
                        anchors.fill: parent
                        source: "qrc:/qml/apps/WebEngineTabView.qml"
                        visible: index === browserController.activeTabIndex && browserRoot.activeUrl.length > 0 && browserRoot.activeUrl !== "about:blank" && browserRoot.activeError.length === 0
                        z: 2
                        onLoaded: {
                            item.privateMode = Qt.binding(function() { return browserController.privateMode })
                            item.permissionRequested.connect(function(origin, feature) {
                                browserRoot.pendingPermissionOrigin = origin
                                browserRoot.pendingPermissionFeature = feature
                                browserRoot.pendingPermissionTabIndex = index
                                browserRoot.permissionPromptVisible = true
                            })
                        }
                    }
                }

                // Website Permission Prompt Banner
                Rectangle {
                    visible: browserRoot.permissionPromptVisible
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 44
                    color: "#eff6ff"
                    z: 15

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(120, parent.width - 150)
                            text: "Allow " + browserRoot.pendingPermissionOrigin + " to access requested browser feature?"
                            color: "#1e3a8a"
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 58; height: 26; radius: 4; color: "#0078d4"
                            Text { anchors.centerIn: parent; text: "Allow"; color: "#ffffff"; font.pixelSize: 11 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var ldr = webEngineRepeater.itemAt(browserRoot.pendingPermissionTabIndex)
                                    if (ldr && ldr.item) {
                                        ldr.item.grantFeaturePermission(browserRoot.pendingPermissionOrigin, browserRoot.pendingPermissionFeature, true)
                                    }
                                    browserRoot.permissionPromptVisible = false
                                }
                            }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 58; height: 26; radius: 4; color: "#e5e7eb"
                            Text { anchors.centerIn: parent; text: "Deny"; color: "#111827"; font.pixelSize: 11 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var ldr = webEngineRepeater.itemAt(browserRoot.pendingPermissionTabIndex)
                                    if (ldr && ldr.item) {
                                        ldr.item.grantFeaturePermission(browserRoot.pendingPermissionOrigin, browserRoot.pendingPermissionFeature, false)
                                    }
                                    browserRoot.permissionPromptVisible = false
                                }
                            }
                        }
                    }

                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#bfdbfe" }
                }

                // Loading progress bar
                Rectangle {
                    visible: browserRoot.activeLoading
                    anchors.top: parent.top
                    anchors.left: parent.left
                    height: 3
                    width: browserRoot.useWebEngine ? (parent.width * (browserRoot.activeLoadProgress / 100.0)) : (parent.width * 0.45)
                    color: "#0078d4"
                    z: 10
                }

                // Error Page
                Column {
                    visible: browserRoot.activeError.length > 0 && !browserRoot.activeLoading
                    anchors.centerIn: parent
                    width: Math.min(440, parent.width - 48)
                    spacing: 10
                    z: 5

                    Text { text: "Unable to Load Page"; color: "#dc2626"; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text: browserRoot.activeError; color: "#4b5563"; font.pixelSize: 13 }
                }

                // Fallback content when WebEngine not available
                Flickable {
                    visible: !browserController.webEngineEnabled && browserController.currentUrl.length > 0 && browserController.currentError.length === 0
                    anchors.fill: parent
                    anchors.margins: 18
                    contentWidth: width
                    contentHeight: pageCol.implicitHeight + 24
                    clip: true

                    Column {
                        id: pageCol
                        width: parent.width
                        spacing: 14

                        Text {
                            width: parent.width
                            text: browserController.currentTitle
                            color: "#0f172a"
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            width: parent.width
                            text: browserController.currentText
                            color: "#334155"
                            font.pixelSize: 13
                            lineHeight: 1.45
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            visible: browserController.currentLinks.length > 0
                            text: "Links on Page"
                            color: "#0f172a"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }

                        Repeater {
                            model: browserController.currentLinks

                            Rectangle {
                                width: parent.width
                                height: resCol.implicitHeight + 14
                                radius: 6
                                color: "#f9fafb"
                                border.width: 1
                                border.color: "#e5e7eb"

                                Column {
                                    id: resCol
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                                    spacing: 3

                                    Row {
                                        width: parent.width
                                        spacing: 8

                                        Text {
                                            width: Math.max(120, parent.width - 78)
                                            text: modelData.label
                                            color: "#0078d4"
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: browserRoot.navigateActive(modelData.url)
                                            }
                                        }

                                        Rectangle {
                                            width: 68; height: 22; radius: 4; color: "#ffffff"; border.width: 1; border.color: "#d1d5db"
                                            Text { anchors.centerIn: parent; text: "Save"; color: "#374151"; font.pixelSize: 10 }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    browserController.downloadUrl(modelData.url)
                                                    browserRoot.downloadsOpen = true
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: modelData.url
                                        color: "#15803d"
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: modelData.description && modelData.description.length > 0
                                        width: parent.width
                                        text: modelData.description ? modelData.description : ""
                                        color: "#4b5563"
                                        font.pixelSize: 12
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Downloads Side Panel - Dark theme
        Rectangle {
            visible: browserRoot.downloadsOpen
            width: 280
            height: contentArea.height
            color: "#1a1a1a"

            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: "#3d3d3d" }

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Text { text: "Downloads"; color: "#e5e7eb"; font.pixelSize: 14; font.weight: Font.DemiBold }

                Text {
                    visible: browserController.downloads.length === 0
                    text: "No downloads yet."
                    color: "#9ca3af"; font.pixelSize: 12
                }

                ListView {
                    width: parent.width
                    height: parent.height - 34
                    clip: true
                    spacing: 8
                    model: browserController.downloads

                    delegate: Rectangle {
                        width: parent ? parent.width : 250
                        height: dlCol.implicitHeight + 16
                        radius: 6
                        color: "#2d2d2d"
                        border.width: 1
                        border.color: "#3d3d3d"

                        Column {
                            id: dlCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                            spacing: 4

                            Text { width: parent.width; text: modelData.fileName; color: "#e5e7eb"; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideRight }

                            Rectangle {
                                visible: modelData.status === "downloading" || modelData.status === "paused"
                                width: parent.width; height: 4; radius: 2; color: "#3d3d3d"
                                Rectangle { width: parent.width * modelData.progress; height: parent.height; radius: 2; color: modelData.status === "paused" ? "#f59e0b" : "#0078d4" }
                            }

                            Text {
                                width: parent.width
                                text: modelData.status === "completed"
                                      ? ("Saved • Category: " + modelData.category)
                                      : (modelData.status === "failed"
                                         ? ("Failed: " + modelData.errorText)
                                         : (modelData.status === "paused"
                                            ? ("Paused • " + Math.round(modelData.progress * 100) + "%")
                                            : (modelData.status === "cancelled" ? "Cancelled" : Math.round(modelData.progress * 100) + "%")))
                                color: modelData.status === "failed" ? "#dc2626" : "#9ca3af"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Row {
                                spacing: 8
                                Rectangle {
                                    visible: modelData.status === "completed"
                                    width: 60; height: 22; radius: 4; color: "#0078d4"
                                    Text { anchors.centerIn: parent; text: "Open"; color: "#ffffff"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: browserController.openDownload(modelData.id)
                                    }
                                }
                                Rectangle {
                                    visible: browserRoot.useWebEngine && (modelData.status === "downloading" || modelData.status === "paused")
                                    width: 60; height: 22; radius: 4; color: "#fef3c7"
                                    Text { anchors.centerIn: parent; text: modelData.status === "paused" ? "Resume" : "Pause"; color: "#92400e"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!browserRoot.currentWebItem) return
                                            if (modelData.status === "paused") browserRoot.currentWebItem.resumeDownload(modelData.id)
                                            else browserRoot.currentWebItem.pauseDownload(modelData.id)
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: modelData.status === "downloading" || modelData.status === "paused"
                                    width: 60; height: 22; radius: 4; color: "#fee2e2"
                                    Text { anchors.centerIn: parent; text: "Cancel"; color: "#dc2626"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (browserRoot.currentWebItem) browserRoot.currentWebItem.cancelDownload(modelData.id)
                                            browserController.cancelDownload(modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Settings & Privacy Side Panel - Dark theme
        Rectangle {
            visible: browserRoot.settingsOpen
            width: 280
            height: contentArea.height
            color: "#1a1a1a"

            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: "#3d3d3d" }

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 14

                Text { text: "Browser Settings"; color: "#e5e7eb"; font.pixelSize: 14; font.weight: Font.DemiBold }

                Column {
                    width: parent.width
                    spacing: 6
                    Text { text: "Default Search Engine"; color: "#9ca3af"; font.pixelSize: 12; font.weight: Font.Medium }
                    Row {
                        spacing: 6
                        Repeater {
                            model: [
                                { id: "google", label: "Google" },
                                { id: "duckduckgo", label: "DuckDuckGo" },
                                { id: "bing", label: "Bing" }
                            ]
                            Rectangle {
                                width: 78; height: 26; radius: 5
                                color: browserController.searchEngine === modelData.id ? "#0078d4" : "#2d2d2d"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: browserController.searchEngine === modelData.id ? "#ffffff" : "#e5e7eb"
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: browserController.searchEngine = modelData.id
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width; height: 34; radius: 6
                    color: browserController.privateMode ? "#1a1a2e" : "#2d2d2d"
                    border.width: 1; border.color: browserController.privateMode ? "#6366f1" : "#3d3d3d"
                    Text {
                        anchors.centerIn: parent
                        text: browserController.privateMode ? "Private Browsing: ON" : "Private Browsing: OFF"
                        color: browserController.privateMode ? "#818cf8" : "#e5e7eb"
                        font.pixelSize: 12; font.weight: Font.Medium
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserController.privateMode = !browserController.privateMode
                    }
                }

                Column {
                    width: parent.width
                    spacing: 8
                    Text { text: "Privacy & Data"; color: "#9ca3af"; font.pixelSize: 12; font.weight: Font.Medium }
                    Rectangle {
                        width: parent.width; height: 30; radius: 6; color: "#2d2d2d"; border.width: 1; border.color: "#3d3d3d"
                        Text { anchors.centerIn: parent; text: "Clear Browsing History"; color: "#e5e7eb"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: browserController.clearHistory()
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 30; radius: 6; color: "#2d2d2d"; border.width: 1; border.color: "#3d3d3d"
                        Text { anchors.centerIn: parent; text: "Clear Cookies & Cache"; color: "#dc2626"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (browserRoot.currentWebItem) {
                                    browserRoot.currentWebItem.clearBrowserData()
                                }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 4
                    Text { text: "Download Location"; color: "#9ca3af"; font.pixelSize: 12; font.weight: Font.Medium }
                    Text {
                        width: parent.width
                        text: fileIndexService.downloadsDir
                        color: "#0078d4"
                        font.pixelSize: 11
                        wrapMode: Text.WrapAnywhere
                    }
                }

                // New Tab Customization
                Column {
                    width: parent.width
                    spacing: 8
                    Text { text: "New Tab Customization"; color: "#9ca3af"; font.pixelSize: 12; font.weight: Font.Medium }
                    Rectangle {
                        width: parent.width; height: 30; radius: 6; color: "#2d2d2d"; border.width: 1; border.color: "#3d3d3d"
                        Text { anchors.centerIn: parent; text: "Change Wallpaper"; color: "#e5e7eb"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Open wallpaper picker dialog
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 30; radius: 6; color: "#2d2d2d"; border.width: 1; border.color: "#3d3d3d"
                        Text { anchors.centerIn: parent; text: "Manage Shortcuts"; color: "#e5e7eb"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Open shortcut manager
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 30; radius: 6; color: "#2d2d2d"; border.width: 1; border.color: "#3d3d3d"
                        Text { anchors.centerIn: parent; text: "Reset New Tab"; color: "#e5e7eb"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Reset new tab to defaults
                            }
                        }
                    }
                }
            }
        }
    }
}