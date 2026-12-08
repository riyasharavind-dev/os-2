import QtQuick
import QtQuick.Controls
import "../components"

/**
 * @brief Windows 11 File Explorer-inspired File Manager built on the reusable Screen window.
 */
Screen {
    id: filesRoot
    windowTitle: filesController.activeSection === "storage" ? "This PC" : "File Manager"
    windowIconUrl: "qrc:/assets/files.png"
    width: 900
    height: 560
    minWidth: 640
    minHeight: 400

    property bool contextMenuOpen: false
    property real contextX: 0
    property real contextY: 0
    property var contextItem: null

    property bool sortMenuOpen: false
    property bool moreMenuOpen: false
    property bool foldersExpanded: true
    property bool drivesExpanded: true
    property string activeDialog: "" // "new_folder", "rename", "move", "open_with", "properties"
    property string dialogTargetPath: ""
    property string dialogTitle: ""
    property string dialogPlaceholder: ""
    property var propertiesData: ({})
    property string draggedSourcePath: ""

    readonly property var sidebarItems: [
        { id: "home",      label: "Home",      color: "#f59e0b", divider: false },
        { id: "desktop",   label: "Desktop",   color: "#0ea5e9", divider: false },
        { id: "documents", label: "Documents", color: "#64748b", divider: false },
        { id: "downloads", label: "Downloads", color: "#10b981", divider: false },
        { id: "pictures",  label: "Pictures",  color: "#3b82f6", divider: false },
        { id: "music",     label: "Music",     color: "#f97316", divider: false },
        { id: "videos",    label: "Videos",    color: "#8b5cf6", divider: true  },
        { id: "trash",     label: "Trash",     color: "#6b7280", divider: true  },
        { id: "storage",   label: "This PC",   color: "#0078d4", divider: false }
    ]

    function isSelected(path) {
        return filesController.selectedPaths.indexOf(path) !== -1
    }

    function openDialog(mode, targetPath, title, initialText, placeholder) {
        filesRoot.activeDialog = mode
        filesRoot.dialogTargetPath = targetPath || ""
        filesRoot.dialogTitle = title
        filesRoot.dialogPlaceholder = placeholder || ""
        dialogInput.text = initialText || ""
        dialogInput.forceActiveFocus()
        dialogInput.selectAll()
    }

    function openProperties(path) {
        filesRoot.propertiesData = filesController.getProperties(path)
        filesRoot.activeDialog = "properties"
    }

    function iconColorForType(fileType) {
        switch (fileType) {
        case "folder":     return "#f59e0b"
        case "image":      return "#ec4899"
        case "audio":      return "#8b5cf6"
        case "video":      return "#ef4444"
        case "document":   return "#2563eb"
        case "archive":    return "#d97706"
        case "code":       return "#059669"
        case "executable": return "#0f766e"
        default:           return "#64748b"
        }
    }

    function folderAccentForId(id) {
        switch (id) {
        case "desktop":   return "#0ea5e9"
        case "documents": return "#64748b"
        case "downloads": return "#10b981"
        case "music":     return "#f97316"
        case "pictures":  return "#3b82f6"
        case "videos":    return "#8b5cf6"
        default:          return "#f59e0b"
        }
    }

    // Windows 11 style Folder / File / Drive / PC Icon
    component ExplorerIcon: Canvas {
        property string kind: "folder" // "folder", "pc", "drive", "trash", "file"
        property string fileType: "file"
        property color accentColor: "#f59e0b"
        property int iconSize: 24
        width: iconSize
        height: iconSize
        antialiasing: true

        onKindChanged: requestPaint()
        onFileTypeChanged: requestPaint()
        onAccentColorChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height

            if (kind === "pc") {
                ctx.fillStyle = "#0078d4"
                ctx.fillRect(w * 0.14, h * 0.16, w * 0.72, h * 0.52)
                ctx.fillStyle = "#93c5fd"
                ctx.fillRect(w * 0.20, h * 0.22, w * 0.60, h * 0.40)
                ctx.fillStyle = "#4b5563"
                ctx.fillRect(w * 0.42, h * 0.68, w * 0.16, h * 0.12)
                ctx.fillRect(w * 0.28, h * 0.80, w * 0.44, h * 0.08)
            } else if (kind === "drive") {
                ctx.fillStyle = "#d1d5db"
                ctx.strokeStyle = "#6b7280"
                ctx.lineWidth = 1.2
                ctx.beginPath()
                ctx.roundedRect(w * 0.12, h * 0.42, w * 0.76, h * 0.36, 3, 3)
                ctx.fill()
                ctx.stroke()
                ctx.fillStyle = "#374151"
                ctx.fillRect(w * 0.16, h * 0.60, w * 0.68, h * 0.14)
                ctx.fillStyle = "#38bdf8"
                ctx.fillRect(w * 0.22, h * 0.64, w * 0.10, h * 0.05)
            } else if (kind === "trash") {
                ctx.strokeStyle = "#4b5563"
                ctx.fillStyle = "#e5e7eb"
                ctx.lineWidth = 1.3
                ctx.fillRect(w * 0.24, h * 0.28, w * 0.52, h * 0.58)
                ctx.strokeRect(w * 0.24, h * 0.28, w * 0.52, h * 0.58)
                ctx.beginPath()
                ctx.moveTo(w * 0.18, h * 0.26); ctx.lineTo(w * 0.82, h * 0.26)
                ctx.moveTo(w * 0.38, h * 0.16); ctx.lineTo(w * 0.62, h * 0.16)
                ctx.stroke()
            } else if (kind === "folder" || fileType === "folder") {
                ctx.fillStyle = accentColor
                ctx.beginPath()
                ctx.moveTo(w * 0.10, h * 0.22)
                ctx.lineTo(w * 0.40, h * 0.22)
                ctx.lineTo(w * 0.48, h * 0.32)
                ctx.lineTo(w * 0.90, h * 0.32)
                ctx.lineTo(w * 0.90, h * 0.80)
                ctx.lineTo(w * 0.10, h * 0.80)
                ctx.closePath()
                ctx.fill()
                ctx.fillStyle = "#33FFFFFF"
                ctx.fillRect(w * 0.10, h * 0.34, w * 0.80, h * 0.12)
            } else {
                var c = filesRoot.iconColorForType(fileType)
                ctx.fillStyle = "#ffffff"
                ctx.strokeStyle = c
                ctx.lineWidth = 1.4
                ctx.beginPath()
                ctx.moveTo(w * 0.20, h * 0.10)
                ctx.lineTo(w * 0.64, h * 0.10)
                ctx.lineTo(w * 0.82, h * 0.28)
                ctx.lineTo(w * 0.82, h * 0.90)
                ctx.lineTo(w * 0.20, h * 0.90)
                ctx.closePath()
                ctx.fill()
                ctx.stroke()
                ctx.fillStyle = c
                ctx.fillRect(w * 0.24, h * 0.56, w * 0.54, h * 0.24)
            }
        }
    }

    Column {
        anchors.fill: parent
        spacing: 0

        // Zone 1: Windows 11 Command Toolbar
        Rectangle {
            id: commandBar
            width: parent.width
            height: 44
            color: "#f9fafb"
            z: 30

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 12
                spacing: 4

                // + New
                Rectangle {
                    width: 80; height: 30; radius: 4
                    enabled: filesController.activeSection !== "storage" && !filesController.isTrash
                    opacity: enabled ? 1.0 : 0.4
                    color: newMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Row {
                        anchors.centerIn: parent; spacing: 5
                        Text { text: "⊕"; color: "#0078d4"; font.pixelSize: 13 }
                        Text { text: "New ▾"; color: "#111827"; font.pixelSize: 12 }
                    }
                    MouseArea {
                        id: newMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filesRoot.openDialog("new_folder", "", "Create New Folder", "New Folder", "Folder name")
                    }
                }

                Rectangle { width: 1; height: 20; anchors.verticalCenter: parent.verticalCenter; color: "#e5e7eb" }

                // Cut
                Rectangle {
                    width: 32; height: 30; radius: 4
                    enabled: filesController.selectedPaths.length > 0 && !filesController.isTrash
                    opacity: enabled ? 1.0 : 0.35
                    color: cutBtnMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Text { anchors.centerIn: parent; text: "✂"; color: "#111827"; font.pixelSize: 13 }
                    MouseArea {
                        id: cutBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filesController.cutItems(filesController.selectedPaths)
                    }
                }

                // Copy
                Rectangle {
                    width: 32; height: 30; radius: 4
                    enabled: filesController.selectedPaths.length > 0 && !filesController.isTrash
                    opacity: enabled ? 1.0 : 0.35
                    color: copyBtnMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Text { anchors.centerIn: parent; text: "⧉"; color: "#111827"; font.pixelSize: 13 }
                    MouseArea {
                        id: copyBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filesController.copyItems(filesController.selectedPaths)
                    }
                }

                // Paste
                Rectangle {
                    width: 32; height: 30; radius: 4
                    enabled: filesController.hasClipboard && filesController.activeSection !== "storage" && !filesController.isTrash
                    opacity: enabled ? 1.0 : 0.35
                    color: pasteBtnMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Text { anchors.centerIn: parent; text: "📋"; color: "#111827"; font.pixelSize: 12 }
                    MouseArea {
                        id: pasteBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filesController.pasteItems()
                    }
                }

                // Rename
                Rectangle {
                    width: 32; height: 30; radius: 4
                    enabled: filesController.selectedPaths.length === 1 && !filesController.isTrash
                    opacity: enabled ? 1.0 : 0.35
                    color: renBtnMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Text { anchors.centerIn: parent; text: "✎"; color: "#111827"; font.pixelSize: 13 }
                    MouseArea {
                        id: renBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var p = filesController.selectedPaths[0]
                            var parts = p.split("/")
                            filesRoot.openDialog("rename", p, "Rename", parts[parts.length - 1], "New name")
                        }
                    }
                }

                // Delete / Trash
                Rectangle {
                    width: 32; height: 30; radius: 4
                    enabled: filesController.selectedPaths.length > 0
                    opacity: enabled ? 1.0 : 0.35
                    color: delBtnMouse.containsMouse ? "#fee2e2" : "transparent"
                    Text { anchors.centerIn: parent; text: "🗑"; color: "#111827"; font.pixelSize: 12 }
                    MouseArea {
                        id: delBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filesController.deleteItems(filesController.selectedPaths)
                    }
                }

                Rectangle { width: 1; height: 20; anchors.verticalCenter: parent.verticalCenter; color: "#e5e7eb" }

                // Sort
                Rectangle {
                    width: 72; height: 30; radius: 4
                    color: filesRoot.sortMenuOpen ? "#e5e7eb" : (sortBtnMouse.containsMouse ? "#e5e7eb" : "transparent")
                    Text { anchors.centerIn: parent; text: "⇅ Sort ▾"; color: "#111827"; font.pixelSize: 12 }
                    MouseArea {
                        id: sortBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            filesRoot.moreMenuOpen = false
                            filesRoot.sortMenuOpen = !filesRoot.sortMenuOpen
                        }
                    }
                }

                // View (Grid / List)
                Rectangle {
                    width: 72; height: 30; radius: 4
                    color: viewBtnMouse.containsMouse ? "#e5e7eb" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: filesController.viewMode === "list" ? "☰ List" : "⊞ Grid"
                        color: "#111827"; font.pixelSize: 12
                    }
                    MouseArea {
                        id: viewBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: filesController.setViewMode(filesController.viewMode === "list" ? "grid" : "list")
                    }
                }

                // More (...)
                Rectangle {
                    width: 32; height: 30; radius: 4
                    color: filesRoot.moreMenuOpen ? "#e5e7eb" : (moreBtnMouse.containsMouse ? "#e5e7eb" : "transparent")
                    Text { anchors.centerIn: parent; text: "•••"; color: "#111827"; font.pixelSize: 12 }
                    MouseArea {
                        id: moreBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            filesRoot.sortMenuOpen = false
                            filesRoot.moreMenuOpen = !filesRoot.moreMenuOpen
                        }
                    }
                }
            }

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#e5e7eb" }
        }

        // Zone 2: Navigation Bar (Back, Forward, Up, Address Bar, Refresh, Reused SearchBar)
        Rectangle {
            id: navBar
            width: parent.width
            height: 48
            color: "#ffffff"
            z: 20

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                // Back
                Rectangle {
                    width: 28; height: 28; radius: 4
                    color: filesController.canGoBack && backMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: filesController.canGoBack ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "←"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: backMouse; anchors.fill: parent; hoverEnabled: true; enabled: filesController.canGoBack
                        cursorShape: Qt.PointingHandCursor; onClicked: filesController.goBack()
                    }
                }

                // Forward
                Rectangle {
                    width: 28; height: 28; radius: 4
                    color: filesController.canGoForward && fwdMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: filesController.canGoForward ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "→"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: fwdMouse; anchors.fill: parent; hoverEnabled: true; enabled: filesController.canGoForward
                        cursorShape: Qt.PointingHandCursor; onClicked: filesController.goForward()
                    }
                }

                // Up
                Rectangle {
                    width: 28; height: 28; radius: 4
                    color: filesController.canGoUp && upMouse.containsMouse ? "#f3f4f6" : "transparent"
                    opacity: filesController.canGoUp ? 1.0 : 0.35
                    Text { anchors.centerIn: parent; text: "↑"; color: "#111827"; font.pixelSize: 14 }
                    MouseArea {
                        id: upMouse; anchors.fill: parent; hoverEnabled: true; enabled: filesController.canGoUp
                        cursorShape: Qt.PointingHandCursor; onClicked: filesController.goUp()
                    }
                }

                // Windows 11 Address / Location Bar + Refresh
                Rectangle {
                    width: Math.max(180, parent.width - 332)
                    height: 30
                    radius: 4
                    color: "#ffffff"
                    border.width: 1
                    border.color: addressBar.activeFocus ? "#0078d4" : "#d1d5db"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 4
                        spacing: 6

                        ExplorerIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 16
                            kind: filesController.activeSection === "storage" ? "pc" : "folder"
                            accentColor: "#f59e0b"
                        }

                        TextField {
                            id: addressBar
                            width: Math.max(100, parent.width - 54)
                            height: parent.height
                            text: filesController.activeSection === "storage" ? "This PC" : filesController.currentPath
                            enabled: filesController.activeSection !== "storage"
                            color: "#111827"
                            font.pixelSize: 12
                            verticalAlignment: TextInput.AlignVCenter
                            leftPadding: 2
                            rightPadding: 2
                            selectByMouse: true
                            background: Item {}
                            Keys.onReturnPressed: filesController.openPath(text)
                            Keys.onEnterPressed: filesController.openPath(text)
                        }

                        // Refresh button inside address bar
                        Rectangle {
                            width: 24; height: 24; radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: refMouse.containsMouse ? "#f3f4f6" : "transparent"
                            Text { anchors.centerIn: parent; text: "↻"; color: "#374151"; font.pixelSize: 13 }
                            MouseArea {
                                id: refMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: filesController.refresh()
                            }
                        }
                    }
                }

                // Reused SearchBar component from App Menu (same visual style, File Manager search rules)
                SearchBar {
                    id: fileSearchBar
                    width: 210
                    anchors.verticalCenter: parent.verticalCenter
                    placeholderText: "Search " + (filesController.activeSection === "storage" ? "This PC" : filesController.sectionTitle)
                    onTextChanged: filesController.setSearchQuery(text)
                    onEscapePressed: {
                        if (fileSearchBar.text.length > 0) {
                            fileSearchBar.clearSearch()
                        }
                    }
                }
            }

            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#e5e7eb" }
        }

        // Zone 3 & 4: Left Navigation Pane + Main Content Area
        Row {
            width: parent.width
            height: parent.height - commandBar.height - navBar.height

            // Left Navigation Pane
            Rectangle {
                id: sidebar
                width: 192
                height: parent.height
                color: "#ffffff"

                Column {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 2

                    Repeater {
                        model: filesRoot.sidebarItems

                        Column {
                            width: parent.width
                            spacing: 4

                            Rectangle {
                                width: parent.width
                                height: 30
                                radius: 4
                                readonly property bool isSelected: filesController.activeSection === modelData.id
                                color: sideDropArea.containsDrag
                                       ? "#bbf7d0"
                                       : (isSelected ? "#e5e7eb" : (navMouse.containsMouse ? "#f3f4f6" : "transparent"))

                                DropArea {
                                    id: sideDropArea
                                    anchors.fill: parent
                                    enabled: modelData.id !== "storage"
                                    onDropped: {
                                        if (filesRoot.draggedSourcePath.length === 0) return
                                        var paths = filesRoot.isSelected(filesRoot.draggedSourcePath)
                                                    ? filesController.selectedPaths
                                                    : [filesRoot.draggedSourcePath]
                                        if (modelData.id === "trash") {
                                            filesController.deleteItems(paths)
                                        } else {
                                            for (var i = 0; i < filesController.quickLocations.length; ++i) {
                                                if (filesController.quickLocations[i].id === modelData.id) {
                                                    filesController.moveItems(paths, filesController.quickLocations[i].path)
                                                    break
                                                }
                                            }
                                        }
                                        filesRoot.draggedSourcePath = ""
                                    }
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    spacing: 8

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "›"
                                        color: "#9ca3af"
                                        font.pixelSize: 12
                                    }

                                    ExplorerIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 16
                                        kind: modelData.id === "storage" ? "pc" : (modelData.id === "trash" ? "trash" : "folder")
                                        accentColor: modelData.color
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: "#111827"
                                        font.pixelSize: 12
                                        font.weight: parent.parent.isSelected ? Font.DemiBold : Font.Normal
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        filesRoot.contextMenuOpen = false
                                        filesRoot.sortMenuOpen = false
                                        filesRoot.moreMenuOpen = false
                                        fileSearchBar.clearSearch()
                                        filesController.selectSection(modelData.id)
                                    }
                                }
                            }

                            Rectangle {
                                visible: modelData.divider
                                width: parent.width - 8
                                height: 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: "#e5e7eb"
                            }
                        }
                    }
                }

                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: "#e5e7eb" }
            }

            // Main Content Area + Status Bar
            Rectangle {
                width: parent.width - sidebar.width
                height: parent.height
                color: "#ffffff"

                Item {
                    id: mainBody
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: statusBar.top
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(mouse) {
                            filesRoot.sortMenuOpen = false
                            filesRoot.moreMenuOpen = false
                            if (mouse.button === Qt.RightButton && filesController.activeSection !== "storage") {
                                filesRoot.contextItem = null
                                filesRoot.contextX = Math.min(mainBody.width - 176, mouse.x)
                                filesRoot.contextY = Math.min(mainBody.height - 160, mouse.y)
                                filesRoot.contextMenuOpen = true
                            } else {
                                filesRoot.contextMenuOpen = false
                                filesController.clearSelection()
                            }
                        }
                    }

                    // 1. Windows 11 "This PC" View (Folders (6) + Devices and drives (N))
                    Flickable {
                        visible: filesController.activeSection === "storage"
                        anchors.fill: parent
                        anchors.margins: 18
                        contentWidth: width
                        contentHeight: thisPcCol.implicitHeight + 16
                        clip: true

                        Column {
                            id: thisPcCol
                            width: parent.width
                            spacing: 18

                            // Section: Folders (6)
                            Column {
                                width: parent.width
                                spacing: 10

                                Row {
                                    spacing: 6
                                    Text { text: filesRoot.foldersExpanded ? "⌄" : "›"; color: "#4b5563"; font.pixelSize: 13 }
                                    Text { text: "Folders (" + filesController.quickLocations.length + ")"; color: "#1e3a8a"; font.pixelSize: 13; font.weight: Font.Medium }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: filesRoot.foldersExpanded = !filesRoot.foldersExpanded
                                    }
                                }

                                Grid {
                                    visible: filesRoot.foldersExpanded
                                    width: parent.width
                                    columns: Math.max(1, Math.floor(width / 235))
                                    columnSpacing: 14
                                    rowSpacing: 10

                                    Repeater {
                                        model: filesController.quickLocations

                                        Rectangle {
                                            width: 225
                                            height: 52
                                            radius: 4
                                            color: qFolderMouse.containsMouse ? "#eff6ff" : "transparent"
                                            border.width: qFolderMouse.containsMouse ? 1 : 0
                                            border.color: "#bfdbfe"

                                            Row {
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: 10
                                                spacing: 12

                                                ExplorerIcon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    iconSize: 36
                                                    kind: "folder"
                                                    accentColor: filesRoot.folderAccentForId(modelData.id)
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: modelData.name
                                                    color: "#111827"
                                                    font.pixelSize: 12
                                                }
                                            }

                                            MouseArea {
                                                id: qFolderMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: filesController.selectSection(modelData.id)
                                            }
                                        }
                                    }
                                }
                            }

                            // Section: Devices and drives (N)
                            Column {
                                width: parent.width
                                spacing: 10

                                Row {
                                    spacing: 6
                                    Text { text: filesRoot.drivesExpanded ? "⌄" : "›"; color: "#4b5563"; font.pixelSize: 13 }
                                    Text { text: "Devices and drives (" + storageMonitor.volumes.length + ")"; color: "#1e3a8a"; font.pixelSize: 13; font.weight: Font.Medium }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: filesRoot.drivesExpanded = !filesRoot.drivesExpanded
                                    }
                                }

                                Text {
                                    visible: filesRoot.drivesExpanded && storageMonitor.volumes.length === 0
                                    text: "No mounted storage volumes detected."
                                    color: "#6b7280"; font.pixelSize: 12
                                }

                                Grid {
                                    visible: filesRoot.drivesExpanded
                                    width: parent.width
                                    columns: Math.max(1, Math.floor(width / 260))
                                    columnSpacing: 16
                                    rowSpacing: 12

                                    Repeater {
                                        model: storageMonitor.volumes

                                        Rectangle {
                                            width: 250
                                            height: modelData.isRemovable ? 78 : 58
                                            radius: 4
                                            color: volMouse.containsMouse ? "#eff6ff" : "transparent"
                                            border.width: volMouse.containsMouse ? 1 : 0
                                            border.color: "#bfdbfe"

                                            MouseArea {
                                                id: volMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: filesController.openPath(modelData.rootPath)
                                            }

                                            Row {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 10

                                                ExplorerIcon {
                                                    anchors.top: parent.top
                                                    anchors.topMargin: 2
                                                    iconSize: 38
                                                    kind: "drive"
                                                }

                                                Column {
                                                    width: parent.width - 48
                                                    spacing: 4

                                                    Text {
                                                        width: parent.width
                                                        text: modelData.label + " (" + modelData.rootPath + ")"
                                                        color: "#111827"; font.pixelSize: 12
                                                        elide: Text.ElideRight
                                                    }

                                                    Rectangle {
                                                        width: parent.width; height: 11; radius: 1; color: "#e5e7eb"
                                                        border.width: 1; border.color: "#d1d5db"
                                                        Rectangle {
                                                            width: parent.width * modelData.usageRatio
                                                            height: parent.height
                                                            color: modelData.usageRatio > 0.90 ? "#dc2626" : "#0078d4"
                                                        }
                                                    }

                                                    Row {
                                                        width: parent.width
                                                        spacing: 8
                                                        Text {
                                                            text: modelData.freeText + " free of " + modelData.totalText
                                                            color: "#4b5563"; font.pixelSize: 11
                                                        }
                                                    }

                                                    Rectangle {
                                                        visible: modelData.isRemovable
                                                        width: 72; height: 20; radius: 3
                                                        color: "#f3f4f6"; border.width: 1; border.color: "#d1d5db"
                                                        Text { anchors.centerIn: parent; text: "Safe Eject"; color: "#0078d4"; font.pixelSize: 10; font.weight: Font.Medium }
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: storageMonitor.ejectVolume(modelData.rootPath)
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

                    // 2. Empty / Missing Directory State
                    Text {
                        visible: filesController.activeSection !== "storage" && filesController.entries.length === 0
                        anchors.centerIn: parent
                        text: filesController.directoryMissing
                              ? "This folder does not exist."
                              : (fileSearchBar.text.length > 0
                                 ? "No items match your search."
                                 : (filesController.isTrash ? "Trash is empty." : "This folder is empty."))
                        color: "#6b7280"; font.pixelSize: 12
                    }

                    // 3. List View
                    ListView {
                        id: filesListView
                        visible: filesController.activeSection !== "storage" && filesController.viewMode === "list" && filesController.entries.length > 0
                        anchors.fill: parent
                        anchors.margins: 8
                        clip: true
                        spacing: 2
                        model: filesController.entries

                        delegate: Rectangle {
                            id: listRow
                            width: filesListView.width
                            height: 32
                            radius: 4
                            readonly property bool selected: filesRoot.isSelected(modelData.path)
                            color: rowDrop.containsDrag
                                   ? "#bbf7d0"
                                   : (selected ? "#dbeafe" : (rowMouse.containsMouse ? "#f3f4f6" : "transparent"))

                            DropArea {
                                id: rowDrop
                                anchors.fill: parent
                                enabled: modelData.isDir
                                onDropped: {
                                    if (filesRoot.draggedSourcePath.length === 0 || filesRoot.draggedSourcePath === modelData.path) return
                                    var paths = filesRoot.isSelected(filesRoot.draggedSourcePath)
                                                ? filesController.selectedPaths
                                                : [filesRoot.draggedSourcePath]
                                    filesController.moveItems(paths, modelData.path)
                                    filesRoot.draggedSourcePath = ""
                                }
                            }

                            Drag.active: rowMouse.drag.active
                            Drag.hotSpot.x: 16
                            Drag.hotSpot.y: 16

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                drag.target: modelData.path ? listRow : null
                                drag.axis: Drag.XAndYAxis
                                onPressed: function(mouse) {
                                    filesRoot.draggedSourcePath = modelData.path
                                    if (mouse.button === Qt.RightButton) {
                                        if (!filesRoot.isSelected(modelData.path)) {
                                            filesController.selectSingle(modelData.path)
                                        }
                                        var pt = mapToItem(mainBody, mouse.x, mouse.y)
                                        filesRoot.contextItem = modelData
                                        filesRoot.contextX = Math.min(mainBody.width - 176, pt.x)
                                        filesRoot.contextY = Math.min(mainBody.height - 230, pt.y)
                                        filesRoot.contextMenuOpen = true
                                    } else {
                                        filesRoot.contextMenuOpen = false
                                        if (mouse.modifiers & Qt.ControlModifier) {
                                            filesController.toggleSelection(modelData.path)
                                        } else if (mouse.modifiers & Qt.ShiftModifier) {
                                            filesController.selectRangeTo(modelData.path)
                                        } else {
                                            filesController.selectSingle(modelData.path)
                                        }
                                    }
                                }
                                onReleased: {
                                    listRow.Drag.drop()
                                    listRow.x = 0
                                    listRow.y = 0
                                }
                                onDoubleClicked: {
                                    if (modelData.isDir) {
                                        fileSearchBar.clearSearch()
                                        filesController.openPath(modelData.path)
                                    } else {
                                        filesController.openFile(modelData.path)
                                    }
                                }
                            }

                            Row {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10

                                ExplorerIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 18
                                    kind: modelData.isDir ? "folder" : "file"
                                    fileType: modelData.fileType
                                    accentColor: "#f59e0b"
                                }

                                Text {
                                    width: Math.max(120, parent.width - 230)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name
                                    color: "#111827"; font.pixelSize: 12
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: 80
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.sizeText
                                    color: "#6b7280"; font.pixelSize: 11
                                    horizontalAlignment: Text.AlignRight
                                }

                                Text {
                                    width: 95
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.modifiedText
                                    color: "#6b7280"; font.pixelSize: 11
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }

                    // 4. Grid View
                    GridView {
                        id: filesGridView
                        visible: filesController.activeSection !== "storage" && filesController.viewMode === "grid" && filesController.entries.length > 0
                        anchors.fill: parent
                        anchors.margins: 12
                        clip: true
                        cellWidth: 114
                        cellHeight: 102
                        model: filesController.entries

                        delegate: Rectangle {
                            id: gridTile
                            width: 106
                            height: 94
                            radius: 6
                            readonly property bool selected: filesRoot.isSelected(modelData.path)
                            color: tileDrop.containsDrag
                                   ? "#bbf7d0"
                                   : (selected ? "#dbeafe" : (tileMouse.containsMouse ? "#f3f4f6" : "transparent"))

                            DropArea {
                                id: tileDrop
                                anchors.fill: parent
                                enabled: modelData.isDir
                                onDropped: {
                                    if (filesRoot.draggedSourcePath.length === 0 || filesRoot.draggedSourcePath === modelData.path) return
                                    var paths = filesRoot.isSelected(filesRoot.draggedSourcePath)
                                                ? filesController.selectedPaths
                                                : [filesRoot.draggedSourcePath]
                                    filesController.moveItems(paths, modelData.path)
                                    filesRoot.draggedSourcePath = ""
                                }
                            }

                            Drag.active: tileMouse.drag.active
                            Drag.hotSpot.x: 32
                            Drag.hotSpot.y: 32

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                drag.target: modelData.path ? gridTile : null
                                drag.axis: Drag.XAndYAxis
                                onPressed: function(mouse) {
                                    filesRoot.draggedSourcePath = modelData.path
                                    if (mouse.button === Qt.RightButton) {
                                        if (!filesRoot.isSelected(modelData.path)) {
                                            filesController.selectSingle(modelData.path)
                                        }
                                        var pt = mapToItem(mainBody, mouse.x, mouse.y)
                                        filesRoot.contextItem = modelData
                                        filesRoot.contextX = Math.min(mainBody.width - 176, pt.x)
                                        filesRoot.contextY = Math.min(mainBody.height - 230, pt.y)
                                        filesRoot.contextMenuOpen = true
                                    } else {
                                        filesRoot.contextMenuOpen = false
                                        if (mouse.modifiers & Qt.ControlModifier) {
                                            filesController.toggleSelection(modelData.path)
                                        } else if (mouse.modifiers & Qt.ShiftModifier) {
                                            filesController.selectRangeTo(modelData.path)
                                        } else {
                                            filesController.selectSingle(modelData.path)
                                        }
                                    }
                                }
                                onReleased: gridTile.Drag.drop()
                                onDoubleClicked: {
                                    if (modelData.isDir) {
                                        fileSearchBar.clearSearch()
                                        filesController.openPath(modelData.path)
                                    } else {
                                        filesController.openFile(modelData.path)
                                    }
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                spacing: 6

                                ExplorerIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    iconSize: 42
                                    kind: modelData.isDir ? "folder" : "file"
                                    fileType: modelData.fileType
                                    accentColor: "#f59e0b"
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.name
                                    color: "#111827"; font.pixelSize: 11
                                    maximumLineCount: 2
                                    wrapMode: Text.WrapAnywhere
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    // Right-Click Context Menu
                    Rectangle {
                        visible: filesRoot.contextMenuOpen
                        x: Math.max(8, filesRoot.contextX)
                        y: Math.max(8, filesRoot.contextY)
                        width: 170
                        height: ctxCol.implicitHeight + 12
                        radius: 6
                        color: "#ffffff"
                        border.width: 1
                        border.color: "#d1d5db"
                        z: 50

                        Column {
                            id: ctxCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
                            spacing: 2

                            Repeater {
                                model: filesRoot.contextItem
                                       ? (filesController.isTrash
                                          ? [
                                              { id: "restore",    label: "Restore" },
                                              { id: "delete",     label: "Delete Permanently" },
                                              { id: "properties", label: "Properties" }
                                            ]
                                          : [
                                              { id: "open",       label: "Open" },
                                              { id: "open_with",  label: "Open With..." },
                                              { id: "cut",        label: "Cut" },
                                              { id: "copy",       label: "Copy" },
                                              { id: "rename",     label: "Rename" },
                                              { id: "move",       label: "Move To..." },
                                              { id: "delete",     label: "Move to Trash" },
                                              { id: "properties", label: "Properties" }
                                            ])
                                       : [
                                           { id: "new_folder", label: "New Folder" },
                                           { id: "paste",      label: "Paste" },
                                           { id: "select_all", label: "Select All" },
                                           { id: "refresh",    label: "Refresh" },
                                           { id: "properties", label: "Properties" }
                                         ]

                                Rectangle {
                                    width: ctxCol.width; height: 26; radius: 4
                                    color: ctxItemMouse.containsMouse ? "#0078d4" : "transparent"
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                        text: modelData.label
                                        color: ctxItemMouse.containsMouse ? "#ffffff" : (modelData.id === "delete" ? "#dc2626" : "#111827")
                                        font.pixelSize: 12
                                    }
                                    MouseArea {
                                        id: ctxItemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var item = filesRoot.contextItem
                                            var sel = filesController.selectedPaths
                                            filesRoot.contextMenuOpen = false
                                            if (modelData.id === "open" && item) {
                                                if (item.isDir) { fileSearchBar.clearSearch(); filesController.openPath(item.path) }
                                                else filesController.openFile(item.path)
                                            } else if (modelData.id === "open_with" && item) {
                                                filesRoot.openDialog("open_with", item.path, "Open With Application", "", "Command (e.g. nano, xdg-open)")
                                            } else if (modelData.id === "cut") {
                                                filesController.cutItems(sel.length > 0 ? sel : [item.path])
                                            } else if (modelData.id === "copy") {
                                                filesController.copyItems(sel.length > 0 ? sel : [item.path])
                                            } else if (modelData.id === "paste") {
                                                filesController.pasteItems()
                                            } else if (modelData.id === "rename" && item) {
                                                filesRoot.openDialog("rename", item.path, "Rename", item.name, "New name")
                                            } else if (modelData.id === "move" && item) {
                                                filesRoot.openDialog("move", item.path, "Move To Folder", filesController.currentPath, "Destination folder path")
                                            } else if (modelData.id === "delete") {
                                                filesController.deleteItems(sel.length > 0 ? sel : [item.path])
                                            } else if (modelData.id === "restore") {
                                                filesController.restoreFromTrash(sel.length > 0 ? sel : [item.path])
                                            } else if (modelData.id === "new_folder") {
                                                filesRoot.openDialog("new_folder", "", "Create New Folder", "New Folder", "Folder name")
                                            } else if (modelData.id === "select_all") {
                                                filesController.selectAll()
                                            } else if (modelData.id === "refresh") {
                                                filesController.refresh()
                                            } else if (modelData.id === "properties") {
                                                filesRoot.openProperties(item ? item.path : filesController.currentPath)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Status Bar
                Rectangle {
                    id: statusBar
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 24
                    color: (filesController.errorMessage.length > 0 || storageMonitor.lastError.length > 0) ? "#fef2f2" : "#f9fafb"

                    Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#e5e7eb" }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 12; anchors.rightMargin: 12
                        elide: Text.ElideRight
                        color: (filesController.errorMessage.length > 0 || storageMonitor.lastError.length > 0) ? "#dc2626" : "#4b5563"
                        font.pixelSize: 11
                        text: {
                            if (filesController.errorMessage.length > 0) return filesController.errorMessage
                            if (storageMonitor.lastError.length > 0) return storageMonitor.lastError
                            if (filesController.statusMessage.length > 0) return filesController.statusMessage
                            if (storageMonitor.lastStatus.length > 0) return storageMonitor.lastStatus
                            var base = filesController.activeSection === "storage"
                                       ? (storageMonitor.volumes.length + " drive(s)")
                                       : (filesController.entries.length + " item(s)")
                            if (filesController.selectedPaths.length > 0) {
                                base += "  |  " + filesController.selectedPaths.length + " selected"
                            }
                            return base
                        }
                    }
                }
            }
        }
    }

    // Sort Dropdown
    Rectangle {
        visible: filesRoot.sortMenuOpen
        x: 330
        y: 44
        width: 150
        height: sortCol.implicitHeight + 12
        radius: 6
        color: "#ffffff"
        border.width: 1
        border.color: "#d1d5db"
        z: 60

        Column {
            id: sortCol
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
            spacing: 2

            Repeater {
                model: [
                    { id: "name", label: "Name" },
                    { id: "size", label: "Size" },
                    { id: "date", label: "Date Modified" },
                    { id: "type", label: "Type" }
                ]
                Rectangle {
                    width: sortCol.width; height: 26; radius: 4
                    color: filesController.sortField === modelData.id ? "#dbeafe" : "transparent"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                        text: modelData.label + (filesController.sortField === modelData.id ? (filesController.sortAscending ? "  ↑" : "  ↓") : "")
                        color: "#111827"; font.pixelSize: 12
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (filesController.sortField === modelData.id) {
                                filesController.setSortAscending(!filesController.sortAscending)
                            } else {
                                filesController.setSortField(modelData.id)
                                filesController.setSortAscending(true)
                            }
                            filesRoot.sortMenuOpen = false
                        }
                    }
                }
            }
        }
    }

    // More (...) Dropdown
    Rectangle {
        visible: filesRoot.moreMenuOpen
        x: 470
        y: 44
        width: 160
        height: moreCol.implicitHeight + 12
        radius: 6
        color: "#ffffff"
        border.width: 1
        border.color: "#d1d5db"
        z: 60

        Column {
            id: moreCol
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
            spacing: 2

            Repeater {
                model: [
                    { id: "select_all",  label: "Select All" },
                    { id: "refresh",     label: "Refresh" },
                    { id: "empty_trash", label: "Empty Trash" },
                    { id: "properties",  label: "Properties" }
                ]
                Rectangle {
                    visible: modelData.id !== "empty_trash" || filesController.isTrash
                    width: moreCol.width; height: 26; radius: 4
                    color: moreItemMouse.containsMouse ? "#f3f4f6" : "transparent"
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                        text: modelData.label
                        color: "#111827"; font.pixelSize: 12
                    }
                    MouseArea {
                        id: moreItemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            filesRoot.moreMenuOpen = false
                            if (modelData.id === "select_all") filesController.selectAll()
                            else if (modelData.id === "refresh") filesController.refresh()
                            else if (modelData.id === "empty_trash") filesController.emptyTrash()
                            else if (modelData.id === "properties") {
                                var p = filesController.selectedPaths.length > 0 ? filesController.selectedPaths[0] : filesController.currentPath
                                filesRoot.openProperties(p)
                            }
                        }
                    }
                }
            }
        }
    }

    // Modal Input / Properties Dialog
    Rectangle {
        visible: filesRoot.activeDialog.length > 0
        anchors.fill: parent
        color: "#55000000"
        z: 100

        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.centerIn: parent
            width: 360
            height: dlgCol.implicitHeight + 32
            radius: 8
            color: "#ffffff"
            border.width: 1
            border.color: "#d1d5db"

            Column {
                id: dlgCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 16
                spacing: 12

                Text {
                    text: filesRoot.activeDialog === "properties" ? "Properties" : filesRoot.dialogTitle
                    color: "#111827"; font.pixelSize: 14; font.weight: Font.DemiBold
                }

                Column {
                    visible: filesRoot.activeDialog === "properties"
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { k: "Name",        v: filesRoot.propertiesData.name || "" },
                            { k: "Location",    v: filesRoot.propertiesData.path || "" },
                            { k: "Type",        v: filesRoot.propertiesData.fileType || "" },
                            { k: "Size",        v: filesRoot.propertiesData.sizeText || "" },
                            { k: "Permissions", v: filesRoot.propertiesData.permissions || "" },
                            { k: "Owner",       v: filesRoot.propertiesData.owner || "" },
                            { k: "Modified",    v: filesRoot.propertiesData.modified || "" }
                        ]
                        Row {
                            width: parent.width
                            Text { width: 92; text: modelData.k; color: "#6b7280"; font.pixelSize: 12 }
                            Text { width: parent.width - 92; text: modelData.v; color: "#111827"; font.pixelSize: 12; wrapMode: Text.WrapAnywhere }
                        }
                    }
                }

                TextField {
                    id: dialogInput
                    visible: filesRoot.activeDialog !== "properties"
                    width: parent.width
                    height: 34
                    placeholderText: filesRoot.dialogPlaceholder
                    color: "#111827"; font.pixelSize: 13
                    selectByMouse: true
                    background: Rectangle {
                        radius: 4; color: "#ffffff"; border.width: 1; border.color: "#0078d4"
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 8

                    Rectangle {
                        width: 78; height: 28; radius: 4
                        color: "#f3f4f6"; border.width: 1; border.color: "#d1d5db"
                        Text { anchors.centerIn: parent; text: filesRoot.activeDialog === "properties" ? "Close" : "Cancel"; color: "#111827"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: filesRoot.activeDialog = ""
                        }
                    }

                    Rectangle {
                        visible: filesRoot.activeDialog !== "properties"
                        width: 78; height: 28; radius: 4
                        color: "#0078d4"
                        Text { anchors.centerIn: parent; text: "Apply"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var m = filesRoot.activeDialog
                                var val = dialogInput.text
                                if (m === "new_folder") {
                                    filesController.createFolder(val)
                                } else if (m === "rename") {
                                    filesController.renameItem(filesRoot.dialogTargetPath, val)
                                } else if (m === "move") {
                                    var sel = filesController.selectedPaths
                                    filesController.moveItems(sel.length > 0 ? sel : [filesRoot.dialogTargetPath], val)
                                } else if (m === "open_with") {
                                    filesController.openWith(filesRoot.dialogTargetPath, val)
                                }
                                filesRoot.activeDialog = ""
                            }
                        }
                    }
                }
            }
        }
    }
}
