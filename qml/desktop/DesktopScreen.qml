import QtQuick
import "../apps"

import "../theme" as Design

Rectangle {
    id: desktopRoot
    anchors.fill: parent
    color: shellController.wallpaperBackgroundColor
    focus: true

    property bool appMenuOpen: false
    property bool contextMenuOpen: false
    property bool notificationCenterOpen: false
    property bool controlCenterOpen: false
    property bool filesIconSelected: false
    property bool settingsIconSelected: false
    property bool systemInfoVisible: false
    property string iconViewMode: "medium"
    property string iconSortMode: "name"
    property var filesWindowInstance: null
    property var settingsWindowInstance: null
    property var browserWindowInstance: null
    property var photosWindowInstance: null
    property var systemMonitorWindowInstance: null
    property var runningWindows: []
    property int nextWindowId: 1
    property int topZ: 10
    property int topPinnedZ: 1000000

    function updateWindowZOrder(win) {
        if (!win) {
            return
        }
        if (win.pinned) {
            topPinnedZ += 1
            win.z = topPinnedZ
        } else {
            topZ += 1
            win.z = topZ
        }
    }

    function syncRunningWindows() {
        var next = []
        for (var i = 0; i < runningWindows.length; ++i) {
            var item = runningWindows[i]
            if (!item || !item.windowRef) {
                continue
            }
            next.push({
                windowId: item.windowId,
                appId: item.appId,
                title: item.windowRef.windowTitle,
                iconUrl: appRegistry.iconUrlForApp(item.appId),
                windowRef: item.windowRef,
                active: item.windowRef.active,
                minimized: item.windowRef.minimized
            })
        }
        runningWindows = next
    }

    function activateWindow(win) {
        if (!win) {
            return
        }
        for (var i = 0; i < runningWindows.length; ++i) {
            var w = runningWindows[i].windowRef
            if (w && w !== win) {
                w.active = false
            }
        }
        win.minimized = false
        win.active = true
        if (win.pinned) {
            topPinnedZ += 1
            win.z = topPinnedZ
        } else {
            topZ += 1
            win.z = topZ
        }
        syncRunningWindows()
    }

    function toggleOrFocusWindow(windowId) {
        for (var i = 0; i < runningWindows.length; ++i) {
            if (runningWindows[i].windowId === windowId) {
                var w = runningWindows[i].windowRef
                if (!w) {
                    return
                }
                if (w.minimized || !w.active) {
                    activateWindow(w)
                } else if (w.pinned) {
                    // A pinned window is never minimized by toggling its taskbar entry.
                    activateWindow(w)
                } else {
                    w.minimized = true
                    w.active = false
                    syncRunningWindows()
                }
                return
            }
        }
    }

    function registerWindow(win, appId) {
        var wid = nextWindowId++
        var list = runningWindows.slice(0)
        list.push({
            windowId: wid,
            appId: appId,
            title: win.windowTitle,
            iconUrl: appRegistry.iconUrlForApp(appId),
            windowRef: win,
            active: true,
            minimized: false
        })
        runningWindows = list
        activateWindow(win)

        win.activated.connect(function() {
            desktopRoot.activateWindow(win)
        })
        win.pinnedChanged.connect(function() {
            desktopRoot.updateWindowZOrder(win)
            desktopRoot.syncRunningWindows()
        })
        win.minimizeRequested.connect(function() {
            win.active = false
            desktopRoot.syncRunningWindows()
        })
        win.closeRequested.connect(function() {
            var filtered = []
            for (var i = 0; i < desktopRoot.runningWindows.length; ++i) {
                if (desktopRoot.runningWindows[i].windowId !== wid) {
                    filtered.push(desktopRoot.runningWindows[i])
                }
            }
            desktopRoot.runningWindows = filtered
            if (filesWindowInstance === win) {
                filesWindowInstance = null
            }
            if (settingsWindowInstance === win) {
                settingsWindowInstance = null
            }
            if (browserWindowInstance === win) {
                browserWindowInstance = null
            }
            if (photosWindowInstance === win) {
                photosWindowInstance = null
            }
            if (systemMonitorWindowInstance === win) {
                systemMonitorWindowInstance = null
                systemMonitorController.active = false
            }
            win.destroy()
        })
    }

    function openBrowserWindow() {
        if (browserWindowInstance) {
            activateWindow(browserWindowInstance)
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/BrowserWindow.qml")
        if (comp.status === Component.Ready) {
            var win = comp.createObject(windowLayer, {
                x: Math.max(24, Math.round((windowLayer.width - 920) / 2)),
                y: Math.max(16, Math.round((windowLayer.height - 580) / 2)),
                z: ++topZ,
                active: true
            })
            if (win) {
                browserWindowInstance = win
                registerWindow(win, "browser")
            }
        }
    }

    function openFilesWindow(sectionId) {
        if (sectionId && sectionId.length > 0) {
            filesController.selectSection(sectionId)
        }
        if (filesWindowInstance) {
            activateWindow(filesWindowInstance)
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/FilesWindow.qml")
        if (comp.status === Component.Ready) {
            var win = comp.createObject(windowLayer, {
                x: Math.max(24, Math.round((windowLayer.width - 780) / 2)),
                y: Math.max(16, Math.round((windowLayer.height - 500) / 2)),
                z: ++topZ,
                active: true
            })
            if (win) {
                filesWindowInstance = win
                registerWindow(win, "files")
            }
        }
    }

    function openSettingsWindow(sectionId) {
        var targetSection = sectionId ? sectionId : "update"
        console.info("[Settings] Window request received for section:", targetSection)
        if (settingsWindowInstance) {
            settingsWindowInstance.activeSection = targetSection
            activateWindow(settingsWindowInstance)
            console.info("[Settings] Existing window focused; visible:", settingsWindowInstance.visible)
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/SettingsWindow.qml")
        if (comp.status !== Component.Ready) {
            var loadError = comp.errorString()
            if (loadError.length === 0) {
                loadError = "Settings component status: " + comp.status
            }
            console.error("Failed to load SettingsWindow.qml:", loadError)
            notificationManager.notify("Settings Launch Failed", loadError, "SYSTEM")
            return
        }
        console.info("[Settings] SettingsWindow.qml resolved; creating native window")

        var win = comp.createObject(windowLayer, {
            x: Math.max(24, Math.round((windowLayer.width - 720) / 2)),
            y: Math.max(16, Math.round((windowLayer.height - 480) / 2)),
            z: ++topZ,
            active: true,
            activeSection: targetSection
        })
        if (!win) {
            var createError = comp.errorString()
            if (createError.length === 0) {
                createError = "Settings window creation returned no object."
            }
            console.error("Failed to create SettingsWindow.qml:", createError)
            notificationManager.notify("Settings Launch Failed", createError, "SYSTEM")
            return
        }
        settingsWindowInstance = win
        registerWindow(win, "settings")
        console.info("[Settings] Native window created and shown; visible:", win.visible)
    }

    function openPhotosWindow(imagePath) {
        if (imagePath && imagePath.length > 0) {
            photosController.openFile(imagePath)
        } else {
            photosController.openGalleryHome()
        }
        if (photosWindowInstance) {
            activateWindow(photosWindowInstance)
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/PhotosWindow.qml")
        if (comp.status === Component.Ready) {
            var win = comp.createObject(windowLayer, {
                x: Math.max(24, Math.round((windowLayer.width - 960) / 2)),
                y: Math.max(16, Math.round((windowLayer.height - 620) / 2)),
                z: ++topZ,
                active: true
            })
            if (win) {
                photosWindowInstance = win
                registerWindow(win, "photos")
            }
        } else {
            console.error("Failed to load PhotosWindow.qml:", comp.errorString())
            notificationManager.notify("Photos Launch Failed", comp.errorString(), "SYSTEM")
        }
    }

    function openSystemMonitorWindow(sectionId) {
        if (sectionId && sectionId.length > 0) {
            systemMonitorController.activeSection = sectionId
        }
        if (systemMonitorWindowInstance) {
            activateWindow(systemMonitorWindowInstance)
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/SystemMonitorWindow.qml")
        if (comp.status === Component.Ready) {
            var win = comp.createObject(windowLayer, {
                x: Math.max(24, Math.round((windowLayer.width - 980) / 2)),
                y: Math.max(16, Math.round((windowLayer.height - 640) / 2)),
                z: ++topZ,
                active: true
            })
            if (win) {
                systemMonitorWindowInstance = win
                registerWindow(win, "system-monitor")
            }
        } else {
            console.error("Failed to load SystemMonitorWindow.qml:", comp.errorString())
            notificationManager.notify("System Monitor Launch Failed", comp.errorString(), "SYSTEM")
        }
    }

    function refreshDesktop() {
        filesIconSelected = false
        settingsIconSelected = false
        appMenuOpen = false
        contextMenuOpen = false
        notificationCenterOpen = false
        controlCenterOpen = false
        wallpaperImage.source = ""
        wallpaperImage.source = shellController.wallpaperUrl
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_VolumeUp) { audioManager.adjustVolume(5); volumeOsdTimer.restart(); volumeOsd.visible = true; event.accepted = true }
        else if (event.key === Qt.Key_VolumeDown) { audioManager.adjustVolume(-5); volumeOsdTimer.restart(); volumeOsd.visible = true; event.accepted = true }
        else if (event.key === Qt.Key_VolumeMute) { audioManager.toggleMute(); volumeOsdTimer.restart(); volumeOsd.visible = true; event.accepted = true }
    }

    Keys.onEscapePressed: {
        if (contextMenuOpen) {
            contextMenuOpen = false
        } else if (controlCenterOpen) {
            controlCenterOpen = false
        } else if (notificationCenterOpen) {
            notificationCenterOpen = false
        } else if (appMenuOpen) {
            if (appMenu.userMenuOpen) {
                appMenu.userMenuOpen = false
            } else if (searchService.query.length > 0) {
                appMenu.clearSearch()
            } else {
                appMenuOpen = false
            }
        } else if (systemInfoVisible) {
            systemInfoVisible = false
        }
    }

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: shellController.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: false
    }

    // Desktop backdrop interaction (left-click clears/dismisses, right-click opens ContextMenu)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: function(mouse) {
            desktopRoot.forceActiveFocus()
            desktopRoot.filesIconSelected = false
            desktopRoot.settingsIconSelected = false
            desktopRoot.appMenuOpen = false
            desktopRoot.notificationCenterOpen = false
            desktopRoot.controlCenterOpen = false
            if (mouse.button === Qt.RightButton) {
                var clampedX = Math.max(8, Math.min(mouse.x, desktopRoot.width - contextMenu.width - 8))
                var clampedY = Math.max(8, Math.min(mouse.y, desktopRoot.height - contextMenu.height - 8))
                contextMenu.x = clampedX
                contextMenu.y = clampedY
                desktopRoot.contextMenuOpen = true
            } else {
                desktopRoot.contextMenuOpen = false
            }
        }
    }

    // Desktop icons (positioned cleanly below Top Bar / Island row)
    DesktopIcon {
        id: filesDesktopIcon
        x: 24
        y: 62
        label: "File Manager"
        iconType: "folder"
        sizeMode: desktopRoot.iconViewMode
        selected: desktopRoot.filesIconSelected
        onClicked: {
            desktopRoot.filesIconSelected = true
            desktopRoot.settingsIconSelected = false
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
        }
        onDoubleClicked: {
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
            desktopRoot.openFilesWindow()
        }
    }

    DesktopIcon {
        id: settingsDesktopIcon
        x: 24
        y: filesDesktopIcon.y + filesDesktopIcon.height + 16
        label: "Settings"
        iconType: "settings"
        sizeMode: desktopRoot.iconViewMode
        selected: desktopRoot.settingsIconSelected
        onClicked: {
            desktopRoot.settingsIconSelected = true
            desktopRoot.filesIconSelected = false
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
        }
        onDoubleClicked: {
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
            desktopRoot.openSettingsWindow("update")
        }
    }

    // Application windows workspace (top clearance for Dynamic Island, bottom clearance for app controls)
    Item {
        id: windowLayer
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 52
        anchors.bottomMargin: bottomControlBar.height
        z: 5
    }

    // Right-click desktop context menu
    ContextMenu {
        id: contextMenu
        z: 900
        visible: desktopRoot.contextMenuOpen
        viewMode: desktopRoot.iconViewMode
        sortMode: desktopRoot.iconSortMode
        onActionTriggered: function(actionId) {
            if (actionId === "view_large") {
                desktopRoot.iconViewMode = "large"
            } else if (actionId === "view_medium") {
                desktopRoot.iconViewMode = "medium"
            } else if (actionId === "view_small") {
                desktopRoot.iconViewMode = "small"
            } else if (actionId === "sort_name") {
                desktopRoot.iconSortMode = "name"
            } else if (actionId === "sort_type") {
                desktopRoot.iconSortMode = "type"
            } else if (actionId === "sort_date") {
                desktopRoot.iconSortMode = "date"
            } else if (actionId === "refresh") {
                desktopRoot.refreshDesktop()
            } else if (actionId === "display_settings") {
                desktopRoot.openSettingsWindow("display")
            } else if (actionId === "personalize") {
                desktopRoot.openSettingsWindow("appearance")
            } else if (actionId === "terminal") {
                shellController.launchTerminal()
            } else if (actionId === "system_info") {
                desktopRoot.systemInfoVisible = true
            }
        }
        onCloseRequested: desktopRoot.contextMenuOpen = false
    }

    // Minimal System Information dialog
    Rectangle {
        id: systemInfoCard
        z: 920
        visible: desktopRoot.systemInfoVisible
        anchors.centerIn: parent
        width: 340
        height: sysCol.implicitHeight + 36
        radius: 14

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: "#F2F6FAFF" }
            GradientStop { position: 1.0; color: "#E6E4F0FC" }
        }
        border.width: 1
        border.color: "#B3FFFFFF"

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: sysCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 12

            Text {
                text: "System Information"
                color: "#0f172a"
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            Text {
                width: parent.width
                text: shellController.systemInfoSummary()
                color: "#334155"
                font.pixelSize: 13
                lineHeight: 1.4
                wrapMode: Text.WordWrap
            }

            Rectangle {
                anchors.right: parent.right
                width: 72
                height: 28
                radius: 7
                color: sysCloseMouse.containsMouse ? "#0066d6" : "#007aff"

                Text {
                    anchors.centerIn: parent
                    text: "Close"
                    color: "#ffffff"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: sysCloseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: desktopRoot.systemInfoVisible = false
                }
            }
        }
    }

    AppMenu {
        id: appMenu
        z: 945
        open: desktopRoot.appMenuOpen
        apps: searchService.appResults
        anchors.fill: parent
        onOpenPowerSettingsRequested: desktopRoot.openSettingsWindow("power")
        onCloseRequested: desktopRoot.appMenuOpen = false
    }

    Connections {
        target: appRegistry
        function onInternalAppRequested(internalId) {
            if (internalId === "settings") {
                console.info("[Settings] DesktopScreen received internal launch request")
                desktopRoot.openSettingsWindow("update")
            } else if (internalId === "files") {
                desktopRoot.openFilesWindow("")
            } else if (internalId === "browser") {
                desktopRoot.openBrowserWindow()
            } else if (internalId === "photos") {
                desktopRoot.openPhotosWindow("")
            } else if (internalId === "system-monitor") {
                desktopRoot.openSystemMonitorWindow("")
            }
        }
        function onAppsChanged() {
            desktopRoot.syncRunningWindows()
        }
    }

    // Unified bar keeps Launcher, running windows, and Status in separate local QML modules.
    BottomControlBar {
        id: bottomControlBar
        z: 950
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        launcherActive: desktopRoot.appMenuOpen
        controlsActive: desktopRoot.controlCenterOpen
        runningWindows: desktopRoot.runningWindows
        hasUnreadNotifications: typeof notificationManager !== "undefined" && notificationManager.unreadCount > 0
        onLauncherClicked: {
            desktopRoot.contextMenuOpen = false
            desktopRoot.notificationCenterOpen = false
            desktopRoot.controlCenterOpen = false
            if (!desktopRoot.appMenuOpen) appRegistry.refresh()
            desktopRoot.appMenuOpen = !desktopRoot.appMenuOpen
        }
        onWindowClicked: function(windowId) { desktopRoot.toggleOrFocusWindow(windowId) }
        onControlsClicked: {
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
            desktopRoot.notificationCenterOpen = false
            desktopRoot.controlCenterOpen = !desktopRoot.controlCenterOpen
        }
        onBatteryClicked: desktopRoot.openSettingsWindow("battery")
        onBellClicked: {
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
            desktopRoot.controlCenterOpen = false
            desktopRoot.notificationCenterOpen = !desktopRoot.notificationCenterOpen
        }
    }
    Connections {
        target: typeof notificationManager !== "undefined" ? notificationManager : null
        function onHistoryChanged() {
            if (typeof notificationManager !== "undefined")
                bottomControlBar.hasUnreadNotifications = notificationManager.unreadCount > 0
        }
    }
    function restartControlBarModule() { bottomControlBar.restartSection("status") }

    // Outside-click dismiss overlay for right-edge panels (above app windows, below panels)
    MouseArea {
        z: 954
        anchors.fill: parent
        anchors.bottomMargin: bottomControlBar.height
        visible: desktopRoot.controlCenterOpen || desktopRoot.notificationCenterOpen
        onPressed: {
            desktopRoot.controlCenterOpen = false
            desktopRoot.notificationCenterOpen = false
        }
    }

    Component.onCompleted: Design.Theme.setMode(typeof controlCenter !== "undefined" && controlCenter.darkMode ? "dark" : "light")
    Connections {
        target: typeof controlCenter !== "undefined" ? controlCenter : null
        function onDarkModeChanged() { Design.Theme.setMode(controlCenter.darkMode ? "dark" : "light") }
    }
    // Load the Control Center only while open. A QML parse/creation error is
    // contained here, with a local fallback, so DesktopScreen still renders.
    Loader {
        id: controlCenterModule
        objectName: "controlCenterModule"
        z: 955
        anchors.fill: parent
        active: desktopRoot.controlCenterOpen
        asynchronous: true
        source: "ControlCenter.qml"
        onLoaded: item.open = true
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("Control Center module failed to load")
            }
        }
    }
    Connections {
        target: controlCenterModule.item
        function onCloseRequested() { desktopRoot.controlCenterOpen = false }
    }
    Rectangle {
        objectName: "controlCenterModuleFallback"
        z: 955
        width: Design.Theme.dimensions.controlCenterWidth
        height: Design.Theme.dimensions.controlCenterFallbackHeight
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Design.Theme.dimensions.controlCenterRightMargin
        anchors.bottomMargin: Design.Theme.dimensions.controlCenterBottomMargin
        radius: Design.Theme.dimensions.controlCenterPanelRadius
        color: Design.Theme.colors.surface
        border.width: Design.Theme.dimensions.borderWidth
        border.color: Design.Theme.colors.border
        visible: desktopRoot.controlCenterOpen && controlCenterModule.status === Loader.Error
        Text {
            anchors.fill: parent
            anchors.margins: Design.Theme.spacing.large
            text: "Control Center is temporarily unavailable. Close it and try again."
            color: Design.Theme.colors.textPrimary
            wrapMode: Text.WordWrap
            verticalAlignment: Text.AlignVCenter
            font.family: Design.Theme.typography.family
            font.pixelSize: Design.Theme.typography.body
        }
    }

    Connections {
        target: filesController
        function onOpenImageRequested(filePath) {
            desktopRoot.openPhotosWindow(filePath)
        }
    }

    Connections {
        target: photosController
        function onOpenFolderRequested(folderPath) {
            desktopRoot.openFilesWindow("")
        }
    }

    Connections {
        target: controlCenter
        function onOpenSettingsRequested(section) {
            desktopRoot.controlCenterOpen = false
            desktopRoot.openSettingsWindow(section)
        }
        function onOpenNotificationsRequested() {
            desktopRoot.controlCenterOpen = false
            desktopRoot.notificationCenterOpen = true
        }
    }

    // Right-edge macOS-style Notification Center
    NotificationCenter {
        id: notificationCenter
        z: 955
        open: desktopRoot.notificationCenterOpen
        notifications: notificationManager.notifications
        onCloseRequested: desktopRoot.notificationCenterOpen = false
    }

    // Centralized notification click navigation
    Connections {
        target: notificationManager
        function onNavigateRequested(actionType, actionTarget) {
            if (actionType === "settings") {
                var validSettings = ["wifi", "bluetooth", "display", "sound", "appearance", "notifications", "lockscreen", "security", "battery", "power", "apps", "accounts", "system", "update", "ecosystem"]
                if (validSettings.indexOf(actionTarget) !== -1) {
                    desktopRoot.openSettingsWindow(actionTarget)
                    desktopRoot.notificationCenterOpen = false
                }
            } else if (actionType === "files") {
                var validFiles = ["home", "desktop", "documents", "downloads",
                                  "pictures", "music", "videos", "storage"]
                if (validFiles.indexOf(actionTarget) !== -1) {
                    desktopRoot.openFilesWindow(actionTarget)
                    desktopRoot.notificationCenterOpen = false
                }
            } else if (actionType === "app" && actionTarget.length > 0) {
                if (appRegistry.launch(actionTarget)) {
                    desktopRoot.notificationCenterOpen = false
                }
            }
        }
    }

    Connections {
        target: shellController
        function onLockedChanged() {
            if (shellController.locked) {
                desktopRoot.contextMenuOpen = false
                desktopRoot.appMenuOpen = false
                desktopRoot.notificationCenterOpen = false
                desktopRoot.controlCenterOpen = false
            } else {
                desktopRoot.forceActiveFocus()
            }
        }
    }

    // Compact OS-native Volume HUD Overlay
    Timer {
        id: volumeOsdTimer
        interval: 1800
        onTriggered: volumeOsd.visible = false
    }

    Rectangle {
        id: volumeOsd
        z: 960
        visible: false
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: bottomControlBar.top
        anchors.bottomMargin: 18
        width: 220
        height: 44
        radius: 22
        color: "#CC0f172a"
        border.width: 1
        border.color: "#4Dffffff"

        Row {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: audioManager.muted ? "🔇" : "🔊"
                color: "#ffffff"
                font.pixelSize: 15
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 116; height: 6; radius: 3; color: "#4Dffffff"
                Rectangle {
                    width: parent.width * (audioManager.volume / 100.0)
                    height: parent.height; radius: 3
                    color: audioManager.muted ? "#94a3b8" : "#38bdf8"
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: audioManager.muted ? "Mute" : (audioManager.volume + "%")
                color: "#f8fafc"
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }

    // In-session Lock Screen overlay (preserves open windows, notifications, and Island)
    LockScreen {
        id: lockScreen
        z: 990
        visible: shellController.locked
    }

    // Always-visible centralized Dynamic Island (continuous across Desktop and Lock Screen)
    Island {
        id: island
        z: 995
        visible: !shellController.locked || lockScreenSettings.showIsland
        lockedMode: shellController.locked
        hideSensitive: lockScreenSettings.hideSensitive
        showPreviews: lockScreenSettings.notificationsEnabled && lockScreenSettings.showPreviews
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 12
        maxWidth: Math.min(480, parent.width - 48)
    }
}
