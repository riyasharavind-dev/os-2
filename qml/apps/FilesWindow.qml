import QtQuick
import "../components"

/**
 * @brief Files application window with sidebar navigation, real filesystem browsing,
 * and dynamic This PC-style storage discovery inside the reusable Screen window.
 */
Screen {
    id: filesRoot
    windowTitle: "Files"
    width: 780
    height: 500
    minWidth: 540
    minHeight: 360

    readonly property var sidebarItems: [
        { id: "home",      label: "Home",              divider: false },
        { id: "desktop",   label: "Desktop",           divider: false },
        { id: "documents", label: "Documents",         divider: false },
        { id: "downloads", label: "Downloads",         divider: false },
        { id: "pictures",  label: "Pictures",          divider: false },
        { id: "music",     label: "Music",             divider: false },
        { id: "videos",    label: "Videos",            divider: true  },
        { id: "storage",   label: "Storage / Devices", divider: false }
    ]

    Row {
        anchors.fill: parent

        // Left Sidebar
        Rectangle {
            id: sidebar
            width: 188
            height: parent.height
            color: "#f8fafc"

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                Repeater {
                    model: filesRoot.sidebarItems

                    Column {
                        width: parent.width
                        spacing: 6

                        Rectangle {
                            width: parent.width
                            height: 32
                            radius: 8
                            readonly property bool isSelected: filesController.activeSection === modelData.id
                            color: isSelected
                                   ? "#dbeafe"
                                   : (navMouse.containsMouse ? "#e2e8f0" : "transparent")

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                spacing: 9

                                // Minimal geometric indicator
                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: modelData.id === "storage" ? 2 : 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: parent.parent.isSelected ? "#2563eb" : "#64748b"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: parent.parent.isSelected ? "#1e40af" : "#334155"
                                    font.pixelSize: 13
                                    font.weight: parent.parent.isSelected ? Font.DemiBold : Font.Medium
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: filesController.selectSection(modelData.id)
                            }
                        }

                        Rectangle {
                            visible: modelData.divider
                            width: parent.width - 12
                            height: 1
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#e2e8f0"
                        }
                    }
                }
            }

            // Right border
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: 1
                color: "#e2e8f0"
            }
        }

        // Main Content Area
        Rectangle {
            width: parent.width - sidebar.width
            height: parent.height
            color: "#ffffff"

            // Navigation / Header Bar
            Rectangle {
                id: navBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 44
                color: "#ffffff"

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: refreshBtn.left
                    anchors.rightMargin: 10
                    spacing: 8

                    // Back button
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 6
                        color: filesController.canGoBack && backMouse.containsMouse ? "#f1f5f9" : "transparent"
                        border.width: 1
                        border.color: "#e2e8f0"
                        opacity: filesController.canGoBack ? 1.0 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "<"
                            color: "#334155"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: backMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: filesController.canGoBack
                            cursorShape: Qt.PointingHandCursor
                            onClicked: filesController.goBack()
                        }
                    }

                    // Up button
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 6
                        color: filesController.canGoUp && upMouse.containsMouse ? "#f1f5f9" : "transparent"
                        border.width: 1
                        border.color: "#e2e8f0"
                        opacity: filesController.canGoUp ? 1.0 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "^"
                            color: "#334155"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: upMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: filesController.canGoUp
                            cursorShape: Qt.PointingHandCursor
                            onClicked: filesController.goUp()
                        }
                    }

                    // Title + Path breadcrumb
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(100, parent.width - 80)

                        Text {
                            text: filesController.sectionTitle
                            color: "#0f172a"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            width: parent.width
                        }

                        Text {
                            visible: filesController.currentPath.length > 0
                            text: filesController.currentPath
                            color: "#64748b"
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                            width: parent.width
                        }
                    }
                }

                // Refresh button
                Rectangle {
                    id: refreshBtn
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    width: 64
                    height: 28
                    radius: 6
                    color: refMouse.containsMouse ? "#f1f5f9" : "transparent"
                    border.width: 1
                    border.color: "#e2e8f0"

                    Text {
                        anchors.centerIn: parent
                        text: "Refresh"
                        color: "#334155"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: refMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: filesController.refresh()
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: "#e2e8f0"
                }
            }

            // Body Area
            Item {
                anchors.top: navBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom

                // 1) Home Overview View
                Flickable {
                    anchors.fill: parent
                    anchors.margins: 16
                    contentWidth: width
                    contentHeight: homeCol.implicitHeight
                    clip: true
                    visible: filesController.activeSection === "home"

                    Column {
                        id: homeCol
                        width: parent.width
                        spacing: 18

                        Text {
                            text: "Folders"
                            color: "#475569"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        Grid {
                            width: parent.width
                            columns: 3
                            columnSpacing: 12
                            rowSpacing: 12

                            Repeater {
                                model: filesController.quickLocations

                                Rectangle {
                                    width: (parent.width - 24) / 3
                                    height: 54
                                    radius: 10
                                    color: locMouse.containsMouse ? "#f1f5f9" : "#f8fafc"
                                    border.width: 1
                                    border.color: "#e2e8f0"

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.margins: 12
                                        spacing: 2

                                        Text {
                                            text: modelData.name
                                            color: "#0f172a"
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                        }
                                        Text {
                                            text: modelData.exists ? "Folder" : "Not created"
                                            color: "#64748b"
                                            font.pixelSize: 11
                                        }
                                    }

                                    MouseArea {
                                        id: locMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: filesController.selectSection(modelData.id)
                                    }
                                }
                            }
                        }

                        Text {
                            text: "Devices & Drives"
                            color: "#475569"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        Grid {
                            width: parent.width
                            columns: 2
                            columnSpacing: 12
                            rowSpacing: 12

                            Repeater {
                                model: storageMonitor.volumes

                                Rectangle {
                                    width: (parent.width - 12) / 2
                                    height: 78
                                    radius: 10
                                    color: homeVolMouse.containsMouse ? "#f1f5f9" : "#f8fafc"
                                    border.width: 1
                                    border.color: "#e2e8f0"

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 6

                                        Row {
                                            width: parent.width
                                            spacing: 6

                                            Text {
                                                text: modelData.label
                                                color: "#0f172a"
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                visible: modelData.isRemovable
                                                text: "(USB)"
                                                color: "#2563eb"
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                            }
                                        }

                                        Rectangle {
                                            width: parent.width
                                            height: 6
                                            radius: 3
                                            color: "#e2e8f0"

                                            Rectangle {
                                                width: parent.width * modelData.usageRatio
                                                height: parent.height
                                                radius: 3
                                                color: modelData.usageRatio > 0.85 ? "#ef4444" : "#3b82f6"
                                            }
                                        }

                                        Text {
                                            text: modelData.freeText + " free of " + modelData.totalText
                                            color: "#64748b"
                                            font.pixelSize: 11
                                        }
                                    }

                                    MouseArea {
                                        id: homeVolMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: filesController.openPath(modelData.rootPath)
                                    }
                                }
                            }
                        }
                    }
                }

                // 2) Storage / Devices View
                Flickable {
                    anchors.fill: parent
                    anchors.margins: 16
                    contentWidth: width
                    contentHeight: storageCol.implicitHeight
                    clip: true
                    visible: filesController.activeSection === "storage"

                    Column {
                        id: storageCol
                        width: parent.width
                        spacing: 12

                        Text {
                            visible: storageMonitor.volumes.length === 0
                            text: "No accessible storage volumes detected."
                            color: "#64748b"
                            font.pixelSize: 13
                        }

                        Repeater {
                            model: storageMonitor.volumes

                            Rectangle {
                                width: parent.width
                                height: 86
                                radius: 10
                                color: volMouse.containsMouse ? "#f1f5f9" : "#f8fafc"
                                border.width: 1
                                border.color: "#e2e8f0"

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 8

                                    Row {
                                        width: parent.width
                                        spacing: 8

                                        Text {
                                            text: modelData.label
                                            color: "#0f172a"
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                        }

                                        Rectangle {
                                            visible: modelData.isRemovable
                                            width: usbLabel.implicitWidth + 12
                                            height: 18
                                            radius: 9
                                            color: "#dbeafe"
                                            anchors.verticalCenter: parent.verticalCenter

                                            Text {
                                                id: usbLabel
                                                anchors.centerIn: parent
                                                text: "Removable"
                                                color: "#1d4ed8"
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.fileSystem
                                            color: "#94a3b8"
                                            font.pixelSize: 11
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 8
                                        radius: 4
                                        color: "#e2e8f0"

                                        Rectangle {
                                            width: parent.width * modelData.usageRatio
                                            height: parent.height
                                            radius: 4
                                            color: modelData.usageRatio > 0.85 ? "#ef4444" : "#3b82f6"
                                        }
                                    }

                                    Text {
                                        text: modelData.usedText + " used  •  " +
                                              modelData.freeText + " free  •  " +
                                              modelData.totalText + " total"
                                        color: "#475569"
                                        font.pixelSize: 12
                                    }
                                }

                                MouseArea {
                                    id: volMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: filesController.openPath(modelData.rootPath)
                                }
                            }
                        }
                    }
                }

                // 3) Directory Browser View
                Item {
                    anchors.fill: parent
                    visible: filesController.activeSection !== "home" &&
                             filesController.activeSection !== "storage"

                    Text {
                        anchors.centerIn: parent
                        visible: filesController.directoryMissing || filesController.entries.length === 0
                        text: filesController.directoryMissing
                              ? "This folder does not exist on disk yet."
                              : "This folder is empty."
                        color: "#64748b"
                        font.pixelSize: 13
                    }

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 8
                        clip: true
                        visible: !filesController.directoryMissing && filesController.entries.length > 0
                        model: filesController.entries
                        spacing: 2

                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 36
                            radius: 7
                            color: rowMouse.containsMouse ? "#f1f5f9" : "transparent"

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Rectangle {
                                    width: 12
                                    height: 12
                                    radius: modelData.isDir ? 3 : 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: modelData.isDir ? "#38bdf8" : "#94a3b8"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(120, parent.width - 210)
                                    text: modelData.name
                                    color: "#0f172a"
                                    font.pixelSize: 13
                                    font.weight: modelData.isDir ? Font.Medium : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 72
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.sizeText
                                    color: "#64748b"
                                    font.pixelSize: 12
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 96
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.modifiedText
                                    color: "#94a3b8"
                                    font.pixelSize: 12
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: modelData.isDir ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onDoubleClicked: {
                                    if (modelData.isDir) {
                                        filesController.openPath(modelData.path)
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
