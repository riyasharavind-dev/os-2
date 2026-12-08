import QtQuick
import "../apps"

Rectangle {
    id: desktopRoot
    anchors.fill: parent
    color: shellController.wallpaperBackgroundColor
    focus: true

    property bool appMenuOpen: false
    property bool contextMenuOpen: false
    property bool notificationCenterOpen: false
    property bool filesIconSelected: false
    property bool settingsIconSelected: false
    property bool systemInfoVisible: false
    property string iconViewMode: "medium"
    property string iconSortMode: "name"
    property var filesWindowInstance: null
    property var settingsWindowInstance: null
    property int topZ: 10

    function openFilesWindow(sectionId) {
        if (sectionId && sectionId.length > 0) {
            filesController.selectSection(sectionId)
        }
        if (filesWindowInstance) {
            filesWindowInstance.minimized = false
            filesWindowInstance.active = true
            topZ += 1
            filesWindowInstance.z = topZ
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/FilesWindow.qml")
        if (comp.status === Component.Ready) {
            var win = comp.createObject(windowLayer, {
                x: Math.max(40, Math.round((desktopRoot.width - 680) / 2)),
                y: Math.max(40, Math.round((desktopRoot.height - 440) / 2)),
                z: ++topZ,
                active: true
            })
            if (win) {
                filesWindowInstance = win
                win.activated.connect(function() {
                    topZ += 1
                    win.z = topZ
                    win.active = true
                })
                win.closeRequested.connect(function() {
                    if (filesWindowInstance === win) {
                        filesWindowInstance = null
                    }
                    win.destroy()
                })
            }
        }
    }

    function openSettingsWindow(sectionId) {
        var targetSection = sectionId ? sectionId : "update"
        if (settingsWindowInstance) {
            settingsWindowInstance.activeSection = targetSection
            settingsWindowInstance.minimized = false
            settingsWindowInstance.active = true
            topZ += 1
            settingsWindowInstance.z = topZ
            return
        }
        var comp = Qt.createComponent("qrc:/qml/apps/SettingsWindow.qml")
        if (comp.status === Component.Ready) {
            var win = comp.createObject(windowLayer, {
                x: Math.max(40, Math.round((desktopRoot.width - 720) / 2)),
                y: Math.max(40, Math.round((desktopRoot.height - 480) / 2)),
                z: ++topZ,
                active: true,
                activeSection: targetSection
            })
            if (win) {
                settingsWindowInstance = win
                win.activated.connect(function() {
                    topZ += 1
                    win.z = topZ
                    win.active = true
                })
                win.closeRequested.connect(function() {
                    if (settingsWindowInstance === win) {
                        settingsWindowInstance = null
                    }
                    win.destroy()
                })
            }
        }
    }

    function refreshDesktop() {
        filesIconSelected = false
        settingsIconSelected = false
        appMenuOpen = false
        contextMenuOpen = false
        notificationCenterOpen = false
        wallpaperImage.source = ""
        wallpaperImage.source = shellController.wallpaperUrl
    }

    Keys.onEscapePressed: {
        if (contextMenuOpen) {
            contextMenuOpen = false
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

    // Desktop icons
    DesktopIcon {
        id: filesDesktopIcon
        x: 24
        y: 24
        label: "Files"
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

    // Application windows container
    Item {
        id: windowLayer
        anchors.fill: parent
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
                desktopRoot.openSettingsWindow("update")
            } else if (internalId === "files") {
                desktopRoot.openFilesWindow("")
            }
        }
    }

    LauncherButton {
        id: launcherButton
        z: 950
        visible: !desktopRoot.appMenuOpen
        active: desktopRoot.appMenuOpen
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 18
        anchors.bottomMargin: 16
        onToggled: {
            desktopRoot.contextMenuOpen = false
            if (!desktopRoot.appMenuOpen) {
                appRegistry.refresh()
            }
            desktopRoot.appMenuOpen = !desktopRoot.appMenuOpen
        }
    }

    ControlBar {
        id: controlBar
        z: 950
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 18
        anchors.bottomMargin: 16
        hasUnreadNotifications: notificationManager.unreadCount > 0
        onControlsClicked: desktopRoot.openSettingsWindow("update")
        onBellClicked: {
            desktopRoot.contextMenuOpen = false
            desktopRoot.appMenuOpen = false
            desktopRoot.notificationCenterOpen = !desktopRoot.notificationCenterOpen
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
                var validSettings = ["display", "appearance", "power", "system", "update"]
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

    // Always-visible centralized Island notification pill
    Island {
        id: island
        z: 960
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 12
        maxWidth: Math.min(480, parent.width - 48)
    }
}
