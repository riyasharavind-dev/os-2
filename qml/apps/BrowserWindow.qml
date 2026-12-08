import QtQuick
import QtQuick.Controls
import "../components"

/**
 * @brief Native multi-tab OS Browser built on the reusable Screen window.
 */
Screen {
    id: browserRoot
    windowTitle: browserController.currentTitle.length > 0
                 ? (browserController.currentTitle + " — Browser")
                 : "Browser"
    width: 920
    height: 580
    minWidth: 640
    minHeight: 400

    property bool downloadsOpen: false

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
                    color: browserController.canGoBack && backMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: browserController.canGoBack ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "←"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: backMouse; anchors.fill: parent; hoverEnabled: true; enabled: browserController.canGoBack
                        cursorShape: Qt.PointingHandCursor; onClicked: browserController.goBack()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: browserController.canGoForward && fwdMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: browserController.canGoForward ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "→"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: fwdMouse; anchors.fill: parent; hoverEnabled: true; enabled: browserController.canGoForward
                        cursorShape: Qt.PointingHandCursor; onClicked: browserController.goForward()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: relMouse.containsMouse ? "#f3f4f6" : "transparent"
                    Text { anchors.centerIn: parent; text: browserController.currentLoading ? "×" : "↻"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: relMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor; onClicked: browserController.reload()
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 6
                    color: homeMouse.containsMouse ? "#f3f4f6" : "transparent"
                    Text { anchors.centerIn: parent; text: "⌂"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: homeMouse; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor; onClicked: browserController.goHome()
                    }
                }

                // Address / Search Field
                TextField {
                    id: urlField
                    width: Math.max(180, parent.width - 280)
                    height: 32
                    placeholderText: "Search or enter website URL"
                    placeholderTextColor: "#9ca3af"
                    text: browserController.currentUrl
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
                    Keys.onReturnPressed: browserController.navigate(text)
                    Keys.onEnterPressed: browserController.navigate(text)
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

                // Start / Home Page when no URL is loaded
                Column {
                    visible: browserController.currentUrl.length === 0 && !browserController.currentLoading
                    anchors.centerIn: parent
                    width: Math.min(460, parent.width - 48)
                    spacing: 14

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
                        text: "Enter a website URL or search query above. Downloaded files are saved once to your centralized Downloads folder and automatically categorized into Videos, Music, Documents, or Pictures."
                        color: "#64748b"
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
                    visible: browserController.currentError.length > 0 && !browserController.currentLoading
                    anchors.centerIn: parent
                    width: Math.min(440, parent.width - 48)
                    spacing: 10

                    Text { text: "Unable to Load Page"; color: "#dc2626"; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text: browserController.currentError; color: "#4b5563"; font.pixelSize: 13 }
                }

                // Loaded Page Content + Clickable Links
                Flickable {
                    visible: browserController.currentUrl.length > 0 && browserController.currentError.length === 0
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

                            Row {
                                width: parent.width
                                spacing: 8

                                Text {
                                    width: Math.max(120, parent.width - 78)
                                    text: modelData.label
                                    color: "#0078d4"
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: browserController.navigate(modelData.url)
                                    }
                                }

                                Rectangle {
                                    width: 68; height: 22; radius: 4
                                    color: "#f3f4f6"; border.width: 1; border.color: "#d1d5db"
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
