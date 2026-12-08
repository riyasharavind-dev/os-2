import QtQuick
import QtQuick.Controls
import "../components"

/**
 * @brief Native multi-tab OS Browser built on the reusable Screen window.
 */
Screen {
    id: browserRoot
    width: 920
    height: 580
    minWidth: 640
    minHeight: 400

    property bool downloadsOpen: false
    readonly property bool useWebEngine: webEngineLoader.status === Loader.Ready && webEngineLoader.item !== null
    readonly property string activeUrl: useWebEngine ? webEngineLoader.item.currentUrl : browserController.currentUrl
    readonly property string activeTitle: useWebEngine ? webEngineLoader.item.currentTitle : browserController.currentTitle
    readonly property bool activeLoading: useWebEngine ? webEngineLoader.item.loading : browserController.currentLoading
    readonly property bool activeCanGoBack: useWebEngine ? webEngineLoader.item.canGoBack : browserController.canGoBack
    readonly property bool activeCanGoForward: useWebEngine ? webEngineLoader.item.canGoForward : browserController.canGoForward
    readonly property string activeError: useWebEngine ? webEngineLoader.item.errorText : browserController.currentError

    windowTitle: activeTitle.length > 0 ? (activeTitle + " — Browser") : "Browser"

    function navigateActive(input) {
        var target = browserController.resolveNavigationTarget(input)
        if (target.length === 0) {
            if (useWebEngine) webEngineLoader.item.navigateTo("")
            else browserController.goHome()
            return
        }
        if (useWebEngine) {
            webEngineLoader.item.navigateTo(target)
        } else {
            browserController.navigate(input)
        }
    }

    Column {
        anchors.fill: parent
        spacing: 0

        // Tab Strip
        Rectangle {
            id: tabStrip
            width: parent.width
            height: 36
            color: "#f3f4f6"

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
                        color: isCurrent ? "#ffffff" : (tabMouse.containsMouse ? "#e5e7eb" : "transparent")

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 6

                            Text {
                                width: parent.width - 22
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.loading ? ("Loading... " + modelData.title) : modelData.title
                                color: "#111827"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: 16; height: 16; radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: closeTabMouse.containsMouse ? "#d1d5db" : "transparent"
                                Text { anchors.centerIn: parent; text: "×"; color: "#4b5563"; font.pixelSize: 12 }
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
                    color: newTabMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Text { anchors.centerIn: parent; text: "+"; color: "#111827"; font.pixelSize: 15; font.weight: Font.Medium }
                    MouseArea {
                        id: newTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserController.newTab()
                    }
                }
            }

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#e5e7eb" }
        }

        // Navigation & Address Bar
        Rectangle {
            id: navBar
            width: parent.width
            height: 44
            color: "#ffffff"

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: browserRoot.activeCanGoBack && backMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: browserRoot.activeCanGoBack ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "←"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: backMouse; anchors.fill: parent; hoverEnabled: true; enabled: browserRoot.activeCanGoBack
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? webEngineLoader.item.goBack() : browserController.goBack()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: browserRoot.activeCanGoForward && fwdMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: browserRoot.activeCanGoForward ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "→"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: fwdMouse; anchors.fill: parent; hoverEnabled: true; enabled: browserRoot.activeCanGoForward
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? webEngineLoader.item.goForward() : browserController.goForward()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: relMouse.containsMouse ? "#f3f4f6" : "transparent"
                    Text { anchors.centerIn: parent; text: browserRoot.activeLoading ? "×" : "↻"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: relMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? webEngineLoader.item.reload() : browserController.reload()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: homeMouse.containsMouse ? "#f3f4f6" : "transparent"
                    Text { anchors.centerIn: parent; text: "⌂"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: homeMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.useWebEngine ? webEngineLoader.item.navigateTo("about:blank") : browserController.goHome()
                    }
                }

                // Address / Search Field
                TextField {
                    id: urlField
                    width: Math.max(160, parent.width - 375)
                    height: 32
                    placeholderText: "Search with " + browserController.searchEngine + " or enter URL"
                    placeholderTextColor: "#9ca3af"
                    color: "#111827"
                    font.pixelSize: 13
                    leftPadding: 12
                    rightPadding: 12
                    selectByMouse: true
                    background: Rectangle {
                        radius: 16
                        color: "#f3f4f6"
                        border.width: 1
                        border.color: urlField.activeFocus ? "#0078d4" : "#e5e7eb"
                    }
                    Keys.onReturnPressed: browserRoot.navigateActive(text)
                    Keys.onEnterPressed: browserRoot.navigateActive(text)

                    Connections {
                        target: browserRoot
                        function onActiveUrlChanged() {
                            if (!urlField.activeFocus) {
                                urlField.text = browserRoot.activeUrl
                            }
                        }
                    }
                }

                // Configurable Search Engine Switcher (DuckDuckGo / Google / Bing)
                Rectangle {
                    width: 88; height: 28; radius: 6
                    color: engMouse.containsMouse ? "#e5e7eb" : "#f3f4f6"
                    border.width: 1; border.color: "#d1d5db"
                    Text {
                        anchors.centerIn: parent
                        text: browserController.searchEngine === "duckduckgo"
                              ? "DuckDuckGo"
                              : (browserController.searchEngine === "google" ? "Google" : "Bing")
                        color: "#111827"; font.pixelSize: 11; font.weight: Font.Medium
                    }
                    MouseArea {
                        id: engMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (browserController.searchEngine === "duckduckgo") browserController.searchEngine = "google"
                            else if (browserController.searchEngine === "google") browserController.searchEngine = "bing"
                            else browserController.searchEngine = "duckduckgo"
                        }
                    }
                }

                // Direct Download URL Button
                Rectangle {
                    width: 82; height: 28; radius: 6
                    color: dlUrlMouse.containsMouse ? "#dbeafe" : "#f3f4f6"
                    border.width: 1; border.color: "#d1d5db"
                    Text { anchors.centerIn: parent; text: "Download"; color: "#1e40af"; font.pixelSize: 11; font.weight: Font.Medium }
                    MouseArea {
                        id: dlUrlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (urlField.text.trim().length > 0) {
                                browserController.downloadUrl(urlField.text)
                                browserRoot.downloadsOpen = true
                            }
                        }
                    }
                }

                // Downloads Drawer Toggle
                Rectangle {
                    width: 34; height: 28; radius: 6
                    color: browserRoot.downloadsOpen ? "#dbeafe" : (dlBtnMouse.containsMouse ? "#f3f4f6" : "transparent")
                    Text { anchors.centerIn: parent; text: "⬇"; color: "#111827"; font.pixelSize: 13 }
                    MouseArea {
                        id: dlBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: browserRoot.downloadsOpen = !browserRoot.downloadsOpen
                    }
                }
            }

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#e5e7eb" }
        }

        // Main Content + Optional Downloads Panel
        Row {
            width: parent.width
            height: parent.height - tabStrip.height - navBar.height

            // Page Viewport
            Rectangle {
                width: browserRoot.downloadsOpen ? (parent.width - 280) : parent.width
                height: parent.height
                color: "#ffffff"

                // Full Qt WebEngine renderer (loaded only when compiled & installed)
                Loader {
                    id: webEngineLoader
                    anchors.fill: parent
                    source: browserController.webEngineEnabled ? "qrc:/qml/apps/WebEngineTabView.qml" : ""
                    visible: browserRoot.useWebEngine && browserRoot.activeUrl.length > 0 && browserRoot.activeUrl !== "about:blank" && browserRoot.activeError.length === 0
                    z: 2
                }

                // Loading progress bar
                Rectangle {
                    visible: browserRoot.activeLoading
                    anchors.top: parent.top
                    anchors.left: parent.left
                    height: 3
                    width: browserRoot.useWebEngine ? (parent.width * (webEngineLoader.item.loadProgress / 100.0)) : (parent.width * 0.45)
                    color: "#0078d4"
                    z: 10
                }

                // Start / Home Page when no URL is loaded
                Column {
                    visible: (browserRoot.activeUrl.length === 0 || browserRoot.activeUrl === "about:blank") && !browserRoot.activeLoading
                    anchors.centerIn: parent
                    width: Math.min(480, parent.width - 48)
                    spacing: 14
                    z: 5

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Project OS Browser"
                        color: "#0f172a"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: browserRoot.useWebEngine
                              ? "Qt WebEngine active (HTML5 / JavaScript / HTTPS). Search with DuckDuckGo or enter any website URL above."
                              : "Running in lightweight HTTP/Search fallback mode. Install qt6-webengine-dev and qml6-module-qtwebengine-quick and rebuild for full HTML5/JS rendering."
                        color: browserRoot.useWebEngine ? "#15803d" : "#b45309"
                        font.pixelSize: 12
                        lineHeight: 1.4
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Downloads Folder: " + fileIndexService.downloadsDir
                        color: "#0078d4"
                        font.pixelSize: 11
                    }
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

                // Loaded Page Content + Clickable Links (Fallback when WebEngine is unavailable)
                Flickable {
                    visible: !browserRoot.useWebEngine && browserController.currentUrl.length > 0 && browserController.currentError.length === 0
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
                                            width: 68; height: 22; radius: 4
                                            color: "#ffffff"; border.width: 1; border.color: "#d1d5db"
                                            Text { anchors.centerIn: parent; text: "Save"; color: "#374151"; font.pixelSize: 10 }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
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

            // Downloads Side Panel
            Rectangle {
                visible: browserRoot.downloadsOpen
                width: 280
                height: parent.height
                color: "#f9fafb"

                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: "#e5e7eb" }

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Text { text: "Downloads"; color: "#111827"; font.pixelSize: 14; font.weight: Font.DemiBold }

                    Text {
                        visible: browserController.downloads.length === 0
                        text: "No downloads yet."
                        color: "#6b7280"; font.pixelSize: 12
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
                            color: "#ffffff"
                            border.width: 1
                            border.color: "#e5e7eb"

                            Column {
                                id: dlCol
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                                spacing: 4

                                Text { width: parent.width; text: modelData.fileName; color: "#111827"; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideRight }

                                Rectangle {
                                    visible: modelData.status === "downloading"
                                    width: parent.width; height: 4; radius: 2; color: "#e5e7eb"
                                    Rectangle { width: parent.width * modelData.progress; height: parent.height; radius: 2; color: "#0078d4" }
                                }

                                Text {
                                    width: parent.width
                                    text: modelData.status === "completed"
                                          ? ("Saved • Category: " + modelData.category)
                                          : (modelData.status === "failed"
                                             ? ("Failed: " + modelData.errorText)
                                             : (modelData.status === "cancelled" ? "Cancelled" : Math.round(modelData.progress * 100) + "%"))
                                    color: modelData.status === "failed" ? "#dc2626" : "#6b7280"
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
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: browserController.openDownload(modelData.id)
                                        }
                                    }
                                    Rectangle {
                                        visible: modelData.status === "downloading"
                                        width: 60; height: 22; radius: 4; color: "#fee2e2"
                                        Text { anchors.centerIn: parent; text: "Cancel"; color: "#dc2626"; font.pixelSize: 11 }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: browserController.cancelDownload(modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
