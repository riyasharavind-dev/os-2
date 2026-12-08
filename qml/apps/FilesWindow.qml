import QtQuick
import QtQuick.Controls
import "../components"

/**
 * @brief Complete File Manager application built on the reusable Screen window.
 */
Screen {
    id: filesRoot
    windowTitle: "File Manager"
    width: 880
    height: 560
    minWidth: 620
    minHeight: 380

    property bool contextMenuOpen: false
    property real contextX: 0
    property real contextY: 0
    property var contextItem: null

    property bool sortMenuOpen: false
    property string activeDialog: "" // "new_folder", "rename", "move", "open_with", "properties"
    property string dialogTargetPath: ""
    property string dialogTitle: ""
    property string dialogPlaceholder: ""
    property var propertiesData: ({})
    property string draggedSourcePath: ""

    readonly property var sidebarItems: [
        { id: "home",      label: "Home",              divider: false },
        { id: "desktop",   label: "Desktop",           divider: false },
        { id: "documents", label: "Documents",         divider: false },
        { id: "downloads", label: "Downloads",         divider: false },
        { id: "pictures",  label: "Pictures",          divider: false },
        { id: "music",     label: "Music",             divider: false },
        { id: "videos",    label: "Videos",            divider: true  },
        { id: "trash",     label: "Trash",             divider: true  },
        { id: "storage",   label: "Storage / Devices", divider: false }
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

    function iconTagForType(fileType) {
        switch (fileType) {
        case "image":      return "IMG"
        case "audio":      return "AUD"
        case "video":      return "VID"
        case "document":   return "DOC"
        case "archive":    return "ZIP"
        case "code":       return "DEV"
        case "executable": return "BIN"
        default:           return "FILE"
        }
    }

    // Reusable vector icon for folders and file types
    component FileTypeIcon: Canvas {
        property string fileType: "file"
        property int iconSize: 24
        width: iconSize
        height: iconSize
        antialiasing: true

        onFileTypeChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height

            if (fileType === "folder") {
                ctx.fillStyle = "#fbbf24"
                ctx.strokeStyle = "#d97706"
                ctx.lineWidth = 1.2
                ctx.beginPath()
                ctx.moveTo(w * 0.1, h * 0.25)
                ctx.lineTo(w * 0.4, h * 0.25)
                ctx.lineTo(w * 0.48, h * 0.34)
                ctx.lineTo(w * 0.9, h * 0.34)
                ctx.lineTo(w * 0.9, h * 0.82)
                ctx.lineTo(w * 0.1, h * 0.82)
                ctx.closePath()
                ctx.fill()
                ctx.stroke()
            } else {
                var accent = filesRoot.iconColorForType(fileType)
                ctx.fillStyle = "#f8fafc"
                ctx.strokeStyle = accent
                ctx.lineWidth = 1.4
                ctx.beginPath()
                ctx.moveTo(w * 0.2, h * 0.1)
                ctx.lineTo(w * 0.65, h * 0.1)
                ctx.lineTo(w * 0.82, h * 0.28)
                ctx.lineTo(w * 0.82, h * 0.9)
                ctx.lineTo(w * 0.2, h * 0.9)
                ctx.closePath()
                ctx.fill()
                ctx.stroke()

                ctx.fillStyle = accent
                ctx.fillRect(w * 0.24, h * 0.56, w * 0.54, h * 0.24)
            }
        }
    }

    Row {
        anchors.fill: parent

        // Left Sidebar
        Rectangle {
            id: sidebar
            width: 190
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
                            id: sideItemRect
                            width: parent.width
                            height: 32
                            radius: 8
                            readonly property bool isSelected: filesController.activeSection === modelData.id
                            color: sideDropArea.containsDrag
                                   ? "#bbf7d0"
                                   : (isSelected
                                      ? "#dbeafe"
                                      : (navMouse.containsMouse ? "#e2e8f0" : "transparent"))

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
                                anchors.leftMargin: 10
                                spacing: 9

                                FileTypeIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 16
                                    fileType: (modelData.id === "trash" || modelData.id === "storage") ? "file" : "folder"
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
                                onClicked: {
                                    filesRoot.contextMenuOpen = false
                                    filesRoot.sortMenuOpen = false
                                    filesController.selectSection(modelData.id)
                                }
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

            // Top Navigation Bar
            Rectangle {
                id: navBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 46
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
                        width: 28; height: 28; radius: 6
                        color: filesController.canGoBack && backMouse.containsMouse ? "#f1f5f9" : "transparent"
                        border.width: 1; border.color: "#e2e8f0"
                        opacity: filesController.canGoBack ? 1.0 : 0.4
                        Text { anchors.centerIn: parent; text: "←"; color: "#334155"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea {
                            id: backMouse; anchors.fill: parent; hoverEnabled: true; enabled: filesController.canGoBack
                            cursorShape: Qt.PointingHandCursor; onClicked: filesController.goBack()
                        }
                    }

                    // Forward
                    Rectangle {
                        width: 28; height: 28; radius: 6
                        color: filesController.canGoForward && fwdMouse.containsMouse ? "#f1f5f9" : "transparent"
                        border.width: 1; border.color: "#e2e8f0"
                        opacity: filesController.canGoForward ? 1.0 : 0.4
                        Text { anchors.centerIn: parent; text: "→"; color: "#334155"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea {
                            id: fwdMouse; anchors.fill: parent; hoverEnabled: true; enabled: filesController.canGoForward
                            cursorShape: Qt.PointingHandCursor; onClicked: filesController.goForward()
                        }
                    }

                    // Up
                    Rectangle {
                        width: 28; height: 28; radius: 6
                        color: filesController.canGoUp && upMouse.containsMouse ? "#f1f5f9" : "transparent"
                        border.width: 1; border.color: "#e2e8f0"
                        opacity: filesController.canGoUp ? 1.0 : 0.4
                        Text { anchors.centerIn: parent; text: "↑"; color: "#334155"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea {
                            id: upMouse; anchors.fill: parent; hoverEnabled: true; enabled: filesController.canGoUp
                            cursorShape: Qt.PointingHandCursor; onClicked: filesController.goUp()
                        }
                    }

                    // Address / Location Bar
                    TextField {
                        id: addressBar
                        width: Math.max(120, parent.width - 370)
                        height: 30
                        text: filesController.activeSection === "storage" ? "Storage / Devices" : filesController.currentPath
                        enabled: filesController.activeSection !== "storage"
                        color: "#0f172a"
                        font.pixelSize: 12
                        leftPadding: 10
                        rightPadding: 10
                        selectByMouse: true
                        Keys.onReturnPressed: filesController.openPath(text)
                        Keys.onEnterPressed: filesController.openPath(text)
                        background: Rectangle {
                            radius: 6
                            color: "#f8fafc"
                            border.width: 1
                            border.color: addressBar.activeFocus ? "#3b82f6" : "#e2e8f0"
                        }
                    }

                    // Search
                    TextField {
                        id: searchBox
                        width: 120
                        height: 30
                        placeholderText: "Search..."
                        placeholderTextColor: "#94a3b8"
                        color: "#0f172a"
                        font.pixelSize: 12
                        leftPadding: 8
                        rightPadding: 8
                        text: filesController.searchQuery
                        onTextChanged: filesController.setSearchQuery(text)
                        background: Rectangle {
                            radius: 6
                            color: "#f8fafc"
                            border.width: 1
                            border.color: searchBox.activeFocus ? "#3b82f6" : "#e2e8f0"
                        }
                    }

                    // Grid / List Toggle
                    Rectangle {
                        width: 48; height: 28; radius: 6
                        color: viewMouse.containsMouse ? "#f1f5f9" : "#f8fafc"
                        border.width: 1; border.color: "#e2e8f0"
                        Text {
                            anchors.centerIn: parent
                            text: filesController.viewMode === "list" ? "Grid" : "List"
                            color: "#334155"; font.pixelSize: 11; font.weight: Font.Medium
                        }
                        MouseArea {
                            id: viewMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: filesController.setViewMode(filesController.viewMode === "list" ? "grid" : "list")
                        }
                    }

                    // Sort Button
                    Rectangle {
                        id: sortBtn
                        width: 62; height: 28; radius: 6
                        color: filesRoot.sortMenuOpen ? "#dbeafe" : (sortMouse.containsMouse ? "#f1f5f9" : "#f8fafc")
                        border.width: 1; border.color: "#e2e8f0"
                        Text {
                            anchors.centerIn: parent
                            text: "Sort " + (filesController.sortAscending ? "▲" : "▼")
                            color: "#334155"; font.pixelSize: 11; font.weight: Font.Medium
                        }
                        MouseArea {
                            id: sortMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: filesRoot.sortMenuOpen = !filesRoot.sortMenuOpen
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: "#e2e8f0"
                }
            }

            // Secondary Action Strip (New Folder / Paste / Trash Actions)
            Rectangle {
                id: actionBar
                anchors.top: navBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 36
                color: "#f8fafc"

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    spacing: 8

                    Rectangle {
                        visible: filesController.activeSection !== "storage" && !filesController.isTrash
                        width: 92; height: 24; radius: 6
                        color: "#ffffff"; border.width: 1; border.color: "#cbd5e1"
                        Text { anchors.centerIn: parent; text: "+ New Folder"; color: "#334155"; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: filesRoot.openDialog("new_folder", "", "Create New Folder", "New Folder", "Folder name")
                        }
                    }

                    Rectangle {
                        visible: filesController.hasClipboard && filesController.activeSection !== "storage" && !filesController.isTrash
                        width: 78; height: 24; radius: 6
                        color: "#dbeafe"; border.width: 1; border.color: "#93c5fd"
                        Text { anchors.centerIn: parent; text: "Paste (" + filesController.clipboardCount + ")"; color: "#1e40af"; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: filesController.pasteItems()
                        }
                    }

                    Rectangle {
                        visible: filesController.isTrash && filesController.selectedPaths.length > 0
                        width: 72; height: 24; radius: 6
                        color: "#dcfce7"; border.width: 1; border.color: "#86efac"
                        Text { anchors.centerIn: parent; text: "Restore"; color: "#15803d"; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: filesController.restoreFromTrash(filesController.selectedPaths)
                        }
                    }

                    Rectangle {
                        visible: filesController.isTrash && filesController.entries.length > 0
                        width: 94; height: 24; radius: 6
                        color: "#fee2e2"; border.width: 1; border.color: "#fecaca"
                        Text { anchors.centerIn: parent; text: "Empty Trash"; color: "#b91c1c"; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: filesController.emptyTrash()
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: filesController.selectedPaths.length > 0
                        text: filesController.selectedPaths.length + " selected"
                        color: "#64748b"
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: "#e2e8f0"
                }
            }

            // Sort Dropdown
            Rectangle {
                visible: filesRoot.sortMenuOpen
                anchors.top: navBar.bottom
                anchors.right: parent.right
                anchors.rightMargin: 10
                width: 150
                height: sortCol.implicitHeight + 12
                radius: 8
                color: "#ffffff"
                border.width: 1
                border.color: "#cbd5e1"
                z: 40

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
                            width: sortCol.width; height: 26; radius: 5
                            color: filesController.sortField === modelData.id ? "#dbeafe" : "transparent"
                            Text {
                                anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                text: modelData.label + (filesController.sortField === modelData.id ? (filesController.sortAscending ? "  ↑" : "  ↓") : "")
                                color: "#0f172a"; font.pixelSize: 12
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

            // Main Content Body
            Item {
                id: mainBody
                anchors.top: actionBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: statusBar.top
                clip: true

                // Empty-space click / right-click
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        filesRoot.sortMenuOpen = false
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

                // 1. Storage / Devices View
                Flickable {
                    visible: filesController.activeSection === "storage"
                    anchors.fill: parent
                    anchors.margins: 16
                    contentWidth: width
                    contentHeight: storageCol.implicitHeight
                    clip: true

                    Column {
                        id: storageCol
                        width: parent.width
                        spacing: 12

                        Text {
                            text: "Drives & Partitions"
                            color: "#0f172a"; font.pixelSize: 14; font.weight: Font.DemiBold
                        }

                        Text {
                            visible: storageMonitor.volumes.length === 0
                            text: "No mounted storage volumes detected."
                            color: "#64748b"; font.pixelSize: 13
                        }

                        Flow {
                            width: parent.width
                            spacing: 12

                            Repeater {
                                model: storageMonitor.volumes

                                Rectangle {
                                    width: Math.max(240, Math.min(310, (parent.width - 12) / 2))
                                    height: modelData.isRemovable ? 114 : 92
                                    radius: 10
                                    color: volMouse.containsMouse ? "#f1f5f9" : "#f8fafc"
                                    border.width: 1
                                    border.color: modelData.isRemovable ? "#93c5fd" : "#e2e8f0"

                                    MouseArea {
                                        id: volMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: filesController.openPath(modelData.rootPath)
                                    }

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 6

                                        Row {
                                            width: parent.width
                                            spacing: 8
                                            Text {
                                                width: parent.width - 78
                                                text: modelData.label + (modelData.isRemovable ? " (USB)" : "")
                                                color: "#0f172a"; font.pixelSize: 13; font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: modelData.fileSystem
                                                color: "#64748b"; font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            width: parent.width; height: 7; radius: 3.5; color: "#e2e8f0"
                                            Rectangle {
                                                width: parent.width * modelData.usageRatio
                                                height: parent.height; radius: 3.5
                                                color: modelData.usageRatio > 0.88 ? "#ef4444" : "#2563eb"
                                            }
                                        }

                                        Text {
                                            text: modelData.usedText + " used  •  " + modelData.freeText + " free of " + modelData.totalText
                                            color: "#475569"; font.pixelSize: 11
                                        }

                                        Rectangle {
                                            visible: modelData.isRemovable
                                            width: 84; height: 22; radius: 6
                                            color: "#ffffff"; border.width: 1; border.color: "#cbd5e1"
                                            Text { anchors.centerIn: parent; text: "Safe Eject"; color: "#1e40af"; font.pixelSize: 11; font.weight: Font.Medium }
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

                // 2. Empty / Missing Directory State
                Text {
                    visible: filesController.activeSection !== "storage" && filesController.entries.length === 0
                    anchors.centerIn: parent
                    text: filesController.directoryMissing ? "This folder does not exist." : (filesController.isTrash ? "Trash is empty." : "This folder is empty.")
                    color: "#94a3b8"; font.pixelSize: 13
                }

                // 3. List View
                ListView {
                    id: filesListView
                    visible: filesController.activeSection !== "storage" && filesController.viewMode === "list" && filesController.entries.length > 0
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true
                    spacing: 2
                    model: filesController.entries

                    delegate: Rectangle {
                        id: listRow
                        width: filesListView.width
                        height: 36
                        radius: 7
                        readonly property bool selected: filesRoot.isSelected(modelData.path)
                        color: rowDrop.containsDrag
                               ? "#bbf7d0"
                               : (selected ? "#dbeafe" : (rowMouse.containsMouse ? "#f1f5f9" : "transparent"))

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
                                    filesController.openPath(modelData.path)
                                } else {
                                    filesController.openFile(modelData.path)
                                }
                            }
                        }

                        Row {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10

                            FileTypeIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 20
                                fileType: modelData.fileType
                            }

                            Text {
                                width: Math.max(120, parent.width - 230)
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.name
                                color: "#0f172a"; font.pixelSize: 13
                                font.weight: modelData.isDir ? Font.Medium : Font.Normal
                                elide: Text.ElideRight
                            }

                            Text {
                                width: 80
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.sizeText
                                color: "#64748b"; font.pixelSize: 12
                                horizontalAlignment: Text.AlignRight
                            }

                            Text {
                                width: 95
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.modifiedText
                                color: "#94a3b8"; font.pixelSize: 11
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
                    cellWidth: 116
                    cellHeight: 104
                    model: filesController.entries

                    delegate: Rectangle {
                        id: gridTile
                        width: 108
                        height: 96
                        radius: 10
                        readonly property bool selected: filesRoot.isSelected(modelData.path)
                        color: tileDrop.containsDrag
                               ? "#bbf7d0"
                               : (selected ? "#dbeafe" : (tileMouse.containsMouse ? "#f1f5f9" : "transparent"))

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

                            FileTypeIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                iconSize: 42
                                fileType: modelData.fileType
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.name
                                color: "#0f172a"; font.pixelSize: 12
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
                    radius: 8
                    color: "#ffffff"
                    border.width: 1
                    border.color: "#cbd5e1"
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
                                width: ctxCol.width; height: 26; radius: 5
                                color: ctxItemMouse.containsMouse ? "#007aff" : "transparent"
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                    text: modelData.label
                                    color: ctxItemMouse.containsMouse ? "#ffffff" : (modelData.id === "delete" ? "#dc2626" : "#0f172a")
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: ctxItemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var item = filesRoot.contextItem
                                        var sel = filesController.selectedPaths
                                        filesRoot.contextMenuOpen = false
                                        if (modelData.id === "open" && item) {
                                            if (item.isDir) filesController.openPath(item.path)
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

            // Bottom Status / Error Bar
            Rectangle {
                id: statusBar
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 26
                color: (filesController.errorMessage.length > 0 || storageMonitor.lastError.length > 0) ? "#fef2f2" : "#f8fafc"

                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#e2e8f0" }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 12; anchors.rightMargin: 12
                    elide: Text.ElideRight
                    color: (filesController.errorMessage.length > 0 || storageMonitor.lastError.length > 0) ? "#dc2626" : "#64748b"
                    font.pixelSize: 11
                    text: {
                        if (filesController.errorMessage.length > 0) return filesController.errorMessage
                        if (storageMonitor.lastError.length > 0) return storageMonitor.lastError
                        if (filesController.statusMessage.length > 0) return filesController.statusMessage
                        if (storageMonitor.lastStatus.length > 0) return storageMonitor.lastStatus
                        if (filesController.activeSection === "storage") return storageMonitor.volumes.length + " storage volume(s)"
                        return filesController.entries.length + " item(s)"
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
            radius: 12
            color: "#ffffff"
            border.width: 1
            border.color: "#cbd5e1"

            Column {
                id: dlgCol
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 16
                spacing: 12

                Text {
                    text: filesRoot.activeDialog === "properties" ? "Properties" : filesRoot.dialogTitle
                    color: "#0f172a"; font.pixelSize: 15; font.weight: Font.DemiBold
                }

                // Properties View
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
                            Text { width: 92; text: modelData.k; color: "#64748b"; font.pixelSize: 12 }
                            Text { width: parent.width - 92; text: modelData.v; color: "#0f172a"; font.pixelSize: 12; wrapMode: Text.WrapAnywhere }
                        }
                    }
                }

                TextField {
                    id: dialogInput
                    visible: filesRoot.activeDialog !== "properties"
                    width: parent.width
                    height: 36
                    placeholderText: filesRoot.dialogPlaceholder
                    color: "#0f172a"; font.pixelSize: 13
                    selectByMouse: true
                    background: Rectangle {
                        radius: 6; color: "#f8fafc"; border.width: 1; border.color: "#cbd5e1"
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 8

                    Rectangle {
                        width: 78; height: 30; radius: 6
                        color: "#f1f5f9"; border.width: 1; border.color: "#cbd5e1"
                        Text { anchors.centerIn: parent; text: filesRoot.activeDialog === "properties" ? "Close" : "Cancel"; color: "#334155"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: filesRoot.activeDialog = ""
                        }
                    }

                    Rectangle {
                        visible: filesRoot.activeDialog !== "properties"
                        width: 78; height: 30; radius: 6
                        color: "#2563eb"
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
