import QtQuick
import "../components"

/**
 * @brief Native OS Photos Gallery & Image Viewer built on the reusable Screen window.
 */
Screen {
    id: photosRoot
    width: 960
    height: 620
    minWidth: 680
    minHeight: 440
    windowTitle: photosController.viewerOpen && photosController.currentFileName.length > 0
                 ? (photosController.currentFileName + " — Photos")
                 : "Photos"

    property bool darkTheme: (typeof controlCenter !== "undefined" && controlCenter.darkMode)
    property bool infoOpen: false
    property bool formatsOpen: false
    property bool addFolderOpen: false
    property bool renameOpen: false
    property bool deleteConfirmOpen: false
    property real panX: 0
    property real panY: 0

    readonly property color bgBase: darkTheme ? "#0f172a" : "#f8fafc"
    readonly property color bgSurface: darkTheme ? "#1e293b" : "#ffffff"
    readonly property color bgSidebar: darkTheme ? "#162032" : "#f1f5f9"
    readonly property color borderClr: darkTheme ? "#334155" : "#e2e8f0"
    readonly property color textPrimary: darkTheme ? "#f8fafc" : "#0f172a"
    readonly property color textSecondary: darkTheme ? "#94a3b8" : "#64748b"
    readonly property color accentClr: "#0078d4"

    Connections {
        target: photosController
        function onViewerChanged() {
            photosRoot.panX = 0
            photosRoot.panY = 0
        }
        function onTransformChanged() {
            if (photosController.fitToWindow || photosController.zoomLevel <= 1.0) {
                photosRoot.panX = 0
                photosRoot.panY = 0
            }
            if (photosController.fullscreen && !photosRoot.maximized) {
                photosRoot.maximized = true
            }
        }
    }

    // Keyboard shortcuts
    Keys.onPressed: function(event) {
        if (renameOpen || addFolderOpen || deleteConfirmOpen) {
            if (event.key === Qt.Key_Escape) {
                renameOpen = false
                addFolderOpen = false
                deleteConfirmOpen = false
                event.accepted = true
            }
            return
        }
        if (photosController.viewerOpen) {
            if (event.key === Qt.Key_Right) { photosController.nextImage(); event.accepted = true }
            else if (event.key === Qt.Key_Left) { photosController.previousImage(); event.accepted = true }
            else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) { photosController.zoomIn(); event.accepted = true }
            else if (event.key === Qt.Key_Minus) { photosController.zoomOut(); event.accepted = true }
            else if (event.key === Qt.Key_0) { photosController.fitToScreen(); event.accepted = true }
            else if (event.key === Qt.Key_1) { photosController.actualSize(); event.accepted = true }
            else if (event.key === Qt.Key_R) { photosController.rotateRight(); event.accepted = true }
            else if (event.key === Qt.Key_L) { photosController.rotateLeft(); event.accepted = true }
            else if (event.key === Qt.Key_F || event.key === Qt.Key_F11) { photosController.toggleFullscreen(); event.accepted = true }
            else if (event.key === Qt.Key_Space) { photosController.toggleSlideshow(); event.accepted = true }
            else if (event.key === Qt.Key_Delete) { deleteConfirmOpen = true; event.accepted = true }
            else if (event.key === Qt.Key_I) { infoOpen = !infoOpen; event.accepted = true }
            else if (event.key === Qt.Key_Escape) {
                if (photosController.fullscreen) photosController.setFullscreen(false)
                else photosController.closeViewer()
                event.accepted = true
            }
        }
    }

    // Drag & Drop local images
    DropArea {
        anchors.fill: parent
        z: 50
        onDropped: function(drop) {
            if (drop.hasUrls) {
                photosController.openDroppedUrls(drop.urls)
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: photosRoot.bgBase

        Row {
            anchors.fill: parent

            // Left Navigation Rail (hidden in Fullscreen Viewer)
            Rectangle {
                id: sideRail
                visible: !photosController.fullscreen
                width: 196
                height: parent.height
                color: photosRoot.bgSidebar

                Rectangle {
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                    width: 1; color: photosRoot.borderClr
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Text {
                        text: "Library"
                        color: photosRoot.textSecondary
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        leftPadding: 8
                        bottomPadding: 2
                    }

                    Repeater {
                        model: [
                            { id: "photos", label: "Photos", icon: "🖼", count: photoIndexService.totalCount },
                            { id: "albums", label: "Albums", icon: "📁", count: photoIndexService.albums.length },
                            { id: "recent", label: "Recent", icon: "🕒", count: photoIndexService.recentPhotos.length },
                            { id: "favourites", label: "Favourites", icon: "★", count: photoIndexService.favouritePhotos.length }
                        ]

                        Rectangle {
                            width: parent.width
                            height: 34
                            radius: 8
                            readonly property bool selected: photosController.section === modelData.id
                            color: selected
                                   ? (photosRoot.darkTheme ? "#1d4ed8" : "#dbeafe")
                                   : (navMouse.containsMouse ? (photosRoot.darkTheme ? "#263349" : "#e2e8f0") : "transparent")

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.icon
                                    font.pixelSize: 13
                                    color: selected && photosRoot.darkTheme ? "#ffffff" : photosRoot.textPrimary
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 52
                                    text: modelData.label
                                    color: selected
                                           ? (photosRoot.darkTheme ? "#ffffff" : "#1e40af")
                                           : photosRoot.textPrimary
                                    font.pixelSize: 13
                                    font.weight: selected ? Font.DemiBold : Font.Normal
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.count
                                    color: selected && photosRoot.darkTheme ? "#bfdbfe" : photosRoot.textSecondary
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: photosController.section = modelData.id
                            }
                        }
                    }

                    Item { width: 1; height: 10 }

                    Text {
                        text: "Tools"
                        color: photosRoot.textSecondary
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        leftPadding: 8
                    }

                    Rectangle {
                        width: parent.width; height: 32; radius: 8
                        color: addFolderMouse.containsMouse ? (photosRoot.darkTheme ? "#263349" : "#e2e8f0") : "transparent"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                            text: "+  Add Folder"; color: photosRoot.textPrimary; font.pixelSize: 12
                        }
                        MouseArea {
                            id: addFolderMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: photosRoot.addFolderOpen = true
                        }
                    }

                    Rectangle {
                        width: parent.width; height: 32; radius: 8
                        color: fmtMouse.containsMouse ? (photosRoot.darkTheme ? "#263349" : "#e2e8f0") : "transparent"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                            text: "ℹ  Decoder Formats"; color: photosRoot.textPrimary; font.pixelSize: 12
                        }
                        MouseArea {
                            id: fmtMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: photosRoot.formatsOpen = !photosRoot.formatsOpen
                        }
                    }

                    Rectangle {
                        width: parent.width; height: 32; radius: 8
                        color: rescanMouse.containsMouse ? (photosRoot.darkTheme ? "#263349" : "#e2e8f0") : "transparent"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                            text: photoIndexService.scanning ? "↻  Scanning..." : "↻  Refresh Gallery"
                            color: photosRoot.textPrimary; font.pixelSize: 12
                        }
                        MouseArea {
                            id: rescanMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: photoIndexService.scanAsync()
                        }
                    }
                }
            }

            // Main Content Area (Gallery OR Dedicated Viewer)
            Item {
                width: photosRoot.fullscreen ? parent.width : (parent.width - sideRail.width)
                height: parent.height

                // ==================== GALLERY / ALBUMS VIEW ====================
                Column {
                    visible: !photosController.viewerOpen
                    anchors.fill: parent
                    spacing: 0

                    // Top Toolbar
                    Rectangle {
                        width: parent.width
                        height: 52
                        color: photosRoot.bgSurface

                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            height: 1; color: photosRoot.borderClr
                        }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 10

                            Rectangle {
                                visible: photosController.section === "albums" && photosController.selectedAlbumPath.length > 0
                                width: 68; height: 30; radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: photosRoot.darkTheme ? "#334155" : "#e2e8f0"
                                Text { anchors.centerIn: parent; text: "← Albums"; color: photosRoot.textPrimary; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: photosController.backToAlbums()
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: photosController.section === "albums"
                                      ? (photosController.selectedAlbumName.length > 0 ? photosController.selectedAlbumName : "Albums")
                                      : (photosController.section === "recent"
                                         ? "Recent Photos"
                                         : (photosController.section === "favourites" ? "Favourites" : "All Photos"))
                                color: photosRoot.textPrimary
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }

                            Item {
                                width: Math.max(20, parent.width - 420)
                                height: 1
                            }

                            SearchBar {
                                width: 230
                                height: 34
                                anchors.verticalCenter: parent.verticalCenter
                                lightStyle: !photosRoot.darkTheme
                                placeholderText: "Search photos, albums, formats..."
                                text: photosController.searchQuery
                                onTextChanged: photosController.searchQuery = text
                            }
                        }
                    }

                    // Status / Error Banner
                    Rectangle {
                        visible: photosController.statusMessage.length > 0 || photosController.errorMessage.length > 0
                        width: parent.width
                        height: 32
                        color: photosController.errorMessage.length > 0 ? "#fee2e2" : "#dbeafe"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 14
                            text: photosController.errorMessage.length > 0 ? photosController.errorMessage : photosController.statusMessage
                            color: photosController.errorMessage.length > 0 ? "#991b1b" : "#1e40af"
                            font.pixelSize: 12
                        }
                    }

                    // Albums Grid
                    GridView {
                        visible: photosController.section === "albums" && photosController.selectedAlbumPath.length === 0
                        width: parent.width
                        height: parent.height - 52 - ((photosController.statusMessage.length > 0 || photosController.errorMessage.length > 0) ? 32 : 0)
                        cellWidth: 190
                        cellHeight: 195
                        leftMargin: 16
                        topMargin: 16
                        clip: true
                        model: photoIndexService.albums

                        delegate: Item {
                            width: 176
                            height: 180

                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: photosRoot.bgSurface
                                border.width: 1
                                border.color: albumMouse.containsMouse ? photosRoot.accentClr : photosRoot.borderClr

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6

                                    Rectangle {
                                        width: parent.width
                                        height: 120
                                        radius: 8
                                        color: photosRoot.darkTheme ? "#0f172a" : "#e2e8f0"
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: modelData.coverThumb
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: modelData.folderName
                                        color: photosRoot.textPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: modelData.count + (modelData.count === 1 ? " photo" : " photos")
                                        color: photosRoot.textSecondary
                                        font.pixelSize: 11
                                    }
                                }

                                MouseArea {
                                    id: albumMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: photosController.openAlbum(modelData.folderPath)
                                }
                            }
                        }
                    }

                    // Photos Chronological Grid (lazy loading with async cached thumbnails)
                    GridView {
                        id: photoGrid
                        visible: !(photosController.section === "albums" && photosController.selectedAlbumPath.length === 0) && photosController.displayedPhotos.length > 0
                        width: parent.width
                        height: parent.height - 52 - ((photosController.statusMessage.length > 0 || photosController.errorMessage.length > 0) ? 32 : 0)
                        cellWidth: 164
                        cellHeight: 164
                        leftMargin: 14
                        topMargin: 14
                        clip: true
                        cacheBuffer: 480
                        model: photosController.displayedPhotos

                        delegate: Item {
                            width: 154
                            height: 154

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: photosRoot.darkTheme ? "#1e293b" : "#e2e8f0"
                                border.width: thumbMouse.containsMouse ? 2 : 1
                                border.color: thumbMouse.containsMouse ? photosRoot.accentClr : photosRoot.borderClr
                                clip: true

                                // Loading placeholder
                                Text {
                                    anchors.centerIn: parent
                                    visible: thumbImg.status === Image.Loading
                                    text: "…"
                                    color: photosRoot.textSecondary
                                    font.pixelSize: 16
                                }

                                Image {
                                    id: thumbImg
                                    anchors.fill: parent
                                    source: modelData.thumbUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize.width: 256
                                    sourceSize.height: 256
                                }

                                // Date Group badge
                                Rectangle {
                                    anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 6
                                    visible: modelData.dateGroup && modelData.dateGroup.length > 0
                                    width: dgText.implicitWidth + 10; height: 18; radius: 9
                                    color: "#990f172a"
                                    Text {
                                        id: dgText; anchors.centerIn: parent
                                        text: modelData.dateGroup ? modelData.dateGroup : ""
                                        color: "#ffffff"; font.pixelSize: 10
                                    }
                                }

                                // Favourite star button
                                Rectangle {
                                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 6
                                    width: 24; height: 24; radius: 12
                                    color: modelData.favourite ? "#cc2563eb" : "#800f172a"
                                    visible: modelData.favourite || thumbMouse.containsMouse
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.favourite ? "★" : "☆"
                                        color: "#ffffff"; font.pixelSize: 12
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: photosController.toggleFavouriteAt(modelData.filePath)
                                    }
                                }

                                MouseArea {
                                    id: thumbMouse
                                    anchors.fill: parent
                                    anchors.topMargin: 28
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: photosController.selectPhoto(index)
                                }
                            }
                        }
                    }

                    // Empty / Loading State
                    Column {
                        visible: photosController.displayedPhotos.length === 0 && !(photosController.section === "albums" && photosController.selectedAlbumPath.length === 0 && photoIndexService.albums.length > 0)
                        width: parent.width
                        topPadding: 76
                        spacing: 12

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 64; height: 64; radius: 18
                            color: photosRoot.darkTheme ? "#1e293b" : "#e2e8f0"
                            Text {
                                anchors.centerIn: parent
                                text: photoIndexService.scanning ? "↻" : "🖼"
                                font.pixelSize: 28
                                color: photosRoot.accentClr
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: photoIndexService.scanning ? "Scanning for photos..." : "No photos yet"
                            color: photosRoot.textPrimary
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(360, parent.width - 48)
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: "Images you add to your Pictures folder will appear here."
                            color: photosRoot.textSecondary
                            font.pixelSize: 13
                        }
                        Rectangle {
                            visible: !photoIndexService.scanning
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 124; height: 34; radius: 8
                            color: openFolderBtnMouse.containsMouse ? "#0066b8" : photosRoot.accentClr
                            Text {
                                anchors.centerIn: parent
                                text: "Open Folder"
                                color: "#ffffff"
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: openFolderBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: photosRoot.addFolderOpen = true
                            }
                        }
                    }
                }

                // ==================== DEDICATED FULL IMAGE VIEWER ====================
                Rectangle {
                    visible: photosController.viewerOpen
                    anchors.fill: parent
                    color: "#0b1120"

                    // Viewer Toolbar
                    Rectangle {
                        id: viewerTopBar
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        height: 48
                        color: "#CC0f172a"
                        z: 20

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 6

                            Rectangle {
                                width: 68; height: 28; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                color: "#33ffffff"
                                Text { anchors.centerIn: parent; text: "← Back"; color: "#ffffff"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: photosController.closeViewer() }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(80, parent.width - 690)
                                text: photosController.currentFileName
                                color: "#f8fafc"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Repeater {
                                model: [
                                    { label: "◀", tip: "prev" },
                                    { label: "▶", tip: "next" },
                                    { label: "−", tip: "zoomout" },
                                    { label: "+", tip: "zoomin" },
                                    { label: "Fit", tip: "fit" },
                                    { label: "1:1", tip: "actual" },
                                    { label: "⟲", tip: "rotl" },
                                    { label: "⟳", tip: "rotr" },
                                    { label: photosController.currentFavourite ? "★" : "☆", tip: "fav" },
                                    { label: photosController.slideshowActive ? "⏸" : "▶ Play", tip: "slide" },
                                    { label: "⛶", tip: "fs" },
                                    { label: "Wallpaper", tip: "wall" },
                                    { label: "Rename", tip: "rename" },
                                    { label: "Copy", tip: "copy" },
                                    { label: "Delete", tip: "del" },
                                    { label: "Info", tip: "info" }
                                ]
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: btnTxt.implicitWidth + 14
                                    height: 28
                                    radius: 6
                                    color: modelData.tip === "del" ? "#99dc2626" : (vbMouse.containsMouse ? "#4Dffffff" : "#26ffffff")
                                    Text { id: btnTxt; anchors.centerIn: parent; text: modelData.label; color: "#ffffff"; font.pixelSize: 11 }
                                    MouseArea {
                                        id: vbMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var t = modelData.tip
                                            if (t === "prev") photosController.previousImage()
                                            else if (t === "next") photosController.nextImage()
                                            else if (t === "zoomout") photosController.zoomOut()
                                            else if (t === "zoomin") photosController.zoomIn()
                                            else if (t === "fit") photosController.fitToScreen()
                                            else if (t === "actual") photosController.actualSize()
                                            else if (t === "rotl") photosController.rotateLeft()
                                            else if (t === "rotr") photosController.rotateRight()
                                            else if (t === "fav") photosController.toggleFavourite()
                                            else if (t === "slide") photosController.toggleSlideshow()
                                            else if (t === "fs") photosController.toggleFullscreen()
                                            else if (t === "wall") photosController.setCurrentAsWallpaper()
                                            else if (t === "rename") { renameField.text = photosController.currentFileName; photosRoot.renameOpen = true }
                                            else if (t === "copy") photosController.copyCurrentImage()
                                            else if (t === "del") photosRoot.deleteConfirmOpen = true
                                            else if (t === "info") photosRoot.infoOpen = !photosRoot.infoOpen
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Central Image Canvas (Zoom, Pan, Animated GIF, Rotation)
                    Item {
                        anchors.top: viewerTopBar.bottom
                        anchors.left: parent.left
                        anchors.right: photosRoot.infoOpen ? metaDrawer.left : parent.right
                        anchors.bottom: parent.bottom
                        clip: true

                        Image {
                            id: staticViewerImg
                            visible: !photosController.currentAnimated && photosController.imageError.length === 0
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: photosRoot.panX
                            anchors.verticalCenterOffset: photosRoot.panY
                            width: photosController.fitToWindow ? parent.width * 0.92 * photosController.zoomLevel : implicitWidth * photosController.zoomLevel
                            height: photosController.fitToWindow ? parent.height * 0.92 * photosController.zoomLevel : implicitHeight * photosController.zoomLevel
                            source: (!photosController.currentAnimated && photosController.currentUrl.length > 0) ? photosController.currentUrl : ""
                            fillMode: Image.PreserveAspectFit
                            autoTransform: true
                            asynchronous: true
                            rotation: photosController.rotation
                            smooth: true
                        }

                        AnimatedImage {
                            visible: photosController.currentAnimated && photosController.imageError.length === 0
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: photosRoot.panX
                            anchors.verticalCenterOffset: photosRoot.panY
                            width: photosController.fitToWindow ? parent.width * 0.92 * photosController.zoomLevel : implicitWidth * photosController.zoomLevel
                            height: photosController.fitToWindow ? parent.height * 0.92 * photosController.zoomLevel : implicitHeight * photosController.zoomLevel
                            source: (photosController.currentAnimated && photosController.currentUrl.length > 0) ? photosController.currentUrl : ""
                            fillMode: Image.PreserveAspectFit
                            rotation: photosController.rotation
                            playing: true
                        }

                        // Unsupported / Corrupt Image Card
                        Column {
                            visible: photosController.imageError.length > 0
                            anchors.centerIn: parent
                            width: 380
                            spacing: 8
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Cannot Display Image"; color: "#f87171"; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: photosController.imageError; color: "#cbd5e1"; font.pixelSize: 13 }
                        }

                        // Mouse Wheel Zoom + Drag Pan
                        MouseArea {
                            anchors.fill: parent
                            property real lastX: 0
                            property real lastY: 0
                            onPressed: function(mouse) { lastX = mouse.x; lastY = mouse.y }
                            onPositionChanged: function(mouse) {
                                if (pressed && photosController.zoomLevel > 1.0) {
                                    photosRoot.panX += (mouse.x - lastX)
                                    photosRoot.panY += (mouse.y - lastY)
                                    lastX = mouse.x
                                    lastY = mouse.y
                                }
                            }
                            onWheel: function(wheel) {
                                if (wheel.angleDelta.y > 0) photosController.zoomIn()
                                else if (wheel.angleDelta.y < 0) photosController.zoomOut()
                            }
                        }
                    }

                    // Metadata Inspector Drawer
                    Rectangle {
                        id: metaDrawer
                        visible: photosRoot.infoOpen
                        anchors.top: viewerTopBar.bottom
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: 260
                        color: "#1e293b"

                        Column {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8
                            Text { text: "Image Properties"; color: "#ffffff"; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: "File: " + (photosController.currentMetadata.fileName || ""); color: "#cbd5e1"; font.pixelSize: 12 }
                            Text { text: "Format: " + (photosController.currentMetadata.format || ""); color: "#cbd5e1"; font.pixelSize: 12 }
                            Text { text: "Dimensions: " + (photosController.currentMetadata.width || 0) + " × " + (photosController.currentMetadata.height || 0); color: "#cbd5e1"; font.pixelSize: 12 }
                            Text { text: "Size: " + Math.round((photosController.currentMetadata.fileSizeBytes || 0) / 1024) + " KB"; color: "#cbd5e1"; font.pixelSize: 12 }
                            Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: "Path: " + (photosController.currentMetadata.filePath || ""); color: "#94a3b8"; font.pixelSize: 11 }
                            Rectangle {
                                width: parent.width; height: 30; radius: 6; color: "#334155"
                                Text { anchors.centerIn: parent; text: "Open Containing Folder"; color: "#ffffff"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: photosController.browseContainingFolder() }
                            }
                        }
                    }
                }
            }
        }

        // ==================== DIALOG OVERLAYS ====================
        // Decoder Formats Modal
        Rectangle {
            visible: photosRoot.formatsOpen
            anchors.centerIn: parent
            width: 360; height: 420; radius: 12; z: 80
            color: photosRoot.bgSurface; border.width: 1; border.color: photosRoot.borderClr
            Column {
                anchors.fill: parent; anchors.margins: 16; spacing: 8
                Row {
                    width: parent.width
                    Text { text: "Image Decoder Support"; color: photosRoot.textPrimary; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width - 24 }
                    Text { text: "✕"; color: photosRoot.textSecondary; font.pixelSize: 13; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: photosRoot.formatsOpen = false } }
                }
                ListView {
                    width: parent.width; height: parent.height - 32; clip: true; spacing: 4
                    model: photosController.formatReport
                    delegate: Row {
                        width: parent.width; height: 22
                        Text { text: modelData.name; color: photosRoot.textPrimary; font.pixelSize: 12; width: parent.width - 90 }
                        Text {
                            text: modelData.available ? "Supported" : "No Plugin"
                            color: modelData.available ? "#16a34a" : "#dc2626"
                            font.pixelSize: 11; font.weight: Font.Medium
                        }
                    }
                }
            }
        }

        // Add Custom Folder Dialog
        Rectangle {
            visible: photosRoot.addFolderOpen
            anchors.centerIn: parent; width: 340; height: 140; radius: 12; z: 80
            color: photosRoot.bgSurface; border.width: 1; border.color: photosRoot.borderClr
            Column {
                anchors.fill: parent; anchors.margins: 16; spacing: 10
                Text { text: "Add Image Folder"; color: photosRoot.textPrimary; font.pixelSize: 14; font.weight: Font.DemiBold }
                Rectangle {
                    width: parent.width; height: 34; radius: 6
                    color: photosRoot.bgBase; border.width: 1; border.color: photosRoot.borderClr
                    Text {
                        visible: folderField.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                        text: "/home/os/Pictures"; color: photosRoot.textSecondary; font.pixelSize: 12
                    }
                    TextInput {
                        id: folderField
                        anchors.fill: parent; anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: photosRoot.textPrimary; font.pixelSize: 12; clip: true
                    }
                }
                Row {
                    anchors.right: parent.right; spacing: 8
                    Rectangle {
                        width: 72; height: 28; radius: 6; color: photosRoot.borderClr
                        Text { anchors.centerIn: parent; text: "Cancel"; color: photosRoot.textPrimary; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: photosRoot.addFolderOpen = false }
                    }
                    Rectangle {
                        width: 72; height: 28; radius: 6; color: photosRoot.accentClr
                        Text { anchors.centerIn: parent; text: "Add"; color: "#ffffff"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { photosController.addCustomFolder(folderField.text); photosRoot.addFolderOpen = false }
                        }
                    }
                }
            }
        }

        // Rename Dialog
        Rectangle {
            visible: photosRoot.renameOpen
            anchors.centerIn: parent; width: 340; height: 140; radius: 12; z: 80
            color: photosRoot.bgSurface; border.width: 1; border.color: photosRoot.borderClr
            Column {
                anchors.fill: parent; anchors.margins: 16; spacing: 10
                Text { text: "Rename Image"; color: photosRoot.textPrimary; font.pixelSize: 14; font.weight: Font.DemiBold }
                Rectangle {
                    width: parent.width; height: 34; radius: 6
                    color: photosRoot.bgBase; border.width: 1; border.color: photosRoot.borderClr
                    TextInput {
                        id: renameField
                        anchors.fill: parent; anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: photosRoot.textPrimary; font.pixelSize: 12; clip: true
                    }
                }
                Row {
                    anchors.right: parent.right; spacing: 8
                    Rectangle {
                        width: 72; height: 28; radius: 6; color: photosRoot.borderClr
                        Text { anchors.centerIn: parent; text: "Cancel"; color: photosRoot.textPrimary; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: photosRoot.renameOpen = false }
                    }
                    Rectangle {
                        width: 72; height: 28; radius: 6; color: photosRoot.accentClr
                        Text { anchors.centerIn: parent; text: "Rename"; color: "#ffffff"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { photosController.renameCurrentImage(renameField.text); photosRoot.renameOpen = false }
                        }
                    }
                }
            }
        }

        // Delete Confirmation Dialog
        Rectangle {
            visible: photosRoot.deleteConfirmOpen
            anchors.centerIn: parent; width: 320; height: 130; radius: 12; z: 80
            color: photosRoot.bgSurface; border.width: 1; border.color: photosRoot.borderClr
            Column {
                anchors.fill: parent; anchors.margins: 16; spacing: 12
                Text { text: "Delete this image permanently?"; color: photosRoot.textPrimary; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { width: parent.width; elide: Text.ElideMiddle; text: photosController.currentFileName; color: photosRoot.textSecondary; font.pixelSize: 12 }
                Row {
                    anchors.right: parent.right; spacing: 8
                    Rectangle {
                        width: 72; height: 28; radius: 6; color: photosRoot.borderClr
                        Text { anchors.centerIn: parent; text: "Cancel"; color: photosRoot.textPrimary; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: photosRoot.deleteConfirmOpen = false }
                    }
                    Rectangle {
                        width: 72; height: 28; radius: 6; color: "#dc2626"
                        Text { anchors.centerIn: parent; text: "Delete"; color: "#ffffff"; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { photosController.deleteCurrentImage(); photosRoot.deleteConfirmOpen = false }
                        }
                    }
                }
            }
        }
    }
}
