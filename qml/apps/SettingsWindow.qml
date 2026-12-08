import QtQuick
import "../components"

/**
 * @brief System Settings window built on the reusable Screen component.
 */
Screen {
    id: settingsRoot
    windowTitle: "Settings"
    width: 720
    height: 480
    minWidth: 520
    minHeight: 360

    property string activeSection: "update"

    readonly property var sidebarItems: [
        { id: "display",    label: "Display" },
        { id: "appearance", label: "Appearance" },
        { id: "lockscreen", label: "Lock Screen" },
        { id: "power",      label: "Power" },
        { id: "system",     label: "System" },
        { id: "update",     label: "Update" }
    ]

    Row {
        anchors.fill: parent

        // Left Sidebar
        Rectangle {
            id: sidebar
            width: 184
            height: parent.height
            color: "#f8fafc"

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                Repeater {
                    model: settingsRoot.sidebarItems

                    Rectangle {
                        width: parent.width
                        height: 32
                        radius: 8
                        readonly property bool isSelected: settingsRoot.activeSection === modelData.id
                        color: isSelected
                               ? "#dbeafe"
                               : (navMouse.containsMouse ? "#e2e8f0" : "transparent")

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            spacing: 9

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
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
                            onClicked: settingsRoot.activeSection = modelData.id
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

            // Display Placeholder
            Column {
                visible: settingsRoot.activeSection === "display"
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12

                Text {
                    text: "Display"
                    color: "#0f172a"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Display resolution and scaling configuration will appear here."
                    color: "#64748b"
                    font.pixelSize: 13
                }
            }

            // Appearance Placeholder
            Column {
                visible: settingsRoot.activeSection === "appearance"
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12

                Text {
                    text: "Appearance"
                    color: "#0f172a"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Wallpaper and theme customization options will appear here."
                    color: "#64748b"
                    font.pixelSize: 13
                }
            }

            // Lock Screen Settings
            Flickable {
                visible: settingsRoot.activeSection === "lockscreen"
                anchors.fill: parent
                anchors.margins: 24
                contentWidth: width
                contentHeight: lockCfgCol.implicitHeight + 16
                clip: true

                property string previewWallpaperUrl: lockScreenSettings.wallpaperUrl

                Column {
                    id: lockCfgCol
                    width: parent.width
                    spacing: 16

                    Text {
                        text: "Lock Screen"
                        color: "#0f172a"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }

                    // Independent Lock Screen Wallpaper Picker & Preview
                    Rectangle {
                        width: parent.width
                        height: wpCol.implicitHeight + 24
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: wpCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 10

                            Text {
                                text: "Lock Screen Wallpaper (Independent of Desktop)"
                                color: "#0f172a"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            Row {
                                width: parent.width
                                spacing: 12

                                // Live Preview
                                Rectangle {
                                    width: 152
                                    height: 86
                                    radius: 8
                                    color: "#0b0f17"
                                    clip: true
                                    border.width: 1
                                    border.color: "#cbd5e1"

                                    Image {
                                        anchors.fill: parent
                                        source: lockCfgCol.parent.parent.previewWallpaperUrl
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                    }
                                }

                                Column {
                                    width: Math.max(120, parent.width - 164)
                                    spacing: 8

                                    Flow {
                                        width: parent.width
                                        spacing: 6

                                        Repeater {
                                            model: lockScreenSettings.availableWallpapers()

                                            Rectangle {
                                                width: wpChipText.implicitWidth + 16
                                                height: 26
                                                radius: 13
                                                readonly property bool isSel:
                                                    lockCfgCol.parent.parent.previewWallpaperUrl === modelData.url
                                                color: isSel ? "#dbeafe" : "#ffffff"
                                                border.width: 1
                                                border.color: isSel ? "#3b82f6" : "#cbd5e1"

                                                Text {
                                                    id: wpChipText
                                                    anchors.centerIn: parent
                                                    text: modelData.name
                                                    color: isSel ? "#1d4ed8" : "#334155"
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: lockCfgCol.parent.parent.previewWallpaperUrl = modelData.url
                                                }
                                            }
                                        }
                                    }

                                    Row {
                                        spacing: 8

                                        Rectangle {
                                            width: 68
                                            height: 28
                                            radius: 7
                                            color: applyWpMouse.containsMouse ? "#0066d6" : "#007aff"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Apply"
                                                color: "#ffffff"
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                id: applyWpMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: lockScreenSettings.wallpaperUrl =
                                                           lockCfgCol.parent.parent.previewWallpaperUrl
                                            }
                                        }

                                        Rectangle {
                                            width: 114
                                            height: 28
                                            radius: 7
                                            color: restWpMouse.containsMouse ? "#e2e8f0" : "#ffffff"
                                            border.width: 1
                                            border.color: "#cbd5e1"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Restore Default"
                                                color: "#334155"
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                id: restWpMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    lockScreenSettings.restoreDefaultWallpaper()
                                                    lockCfgCol.parent.parent.previewWallpaperUrl =
                                                        lockScreenSettings.wallpaperUrl
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Clock, Island, Notification & Power Toggles
                    Rectangle {
                        width: parent.width
                        height: togglesCol.implicitHeight + 20
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: togglesCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 8

                            Repeater {
                                model: [
                                    { key: "showClock",            label: "Show Digital Clock",               val: lockScreenSettings.showClock },
                                    { key: "showDate",             label: "Show Date",                        val: lockScreenSettings.showDate },
                                    { key: "showWeekday",          label: "Show Weekday",                     val: lockScreenSettings.showWeekday },
                                    { key: "showSeconds",          label: "Show Seconds on Clock",            val: lockScreenSettings.showSeconds },
                                    { key: "showIsland",           label: "Show Dynamic Island on Lock Screen", val: lockScreenSettings.showIsland },
                                    { key: "notificationsEnabled", label: "Enable Lock Screen Notifications", val: lockScreenSettings.notificationsEnabled },
                                    { key: "showPreviews",         label: "Show Notification Previews",       val: lockScreenSettings.showPreviews },
                                    { key: "hideSensitive",        label: "Hide Sensitive Notification Content", val: lockScreenSettings.hideSensitive },
                                    { key: "showUnreadBadge",      label: "Show Unread Notification Badge",   val: lockScreenSettings.showUnreadBadge },
                                    { key: "showPowerControls",    label: "Show Power Controls on Lock Screen", val: lockScreenSettings.showPowerControls }
                                ]

                                Item {
                                    width: togglesCol.width
                                    height: 28

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        text: modelData.label
                                        color: "#334155"
                                        font.pixelSize: 13
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        width: 40
                                        height: 22
                                        radius: 11
                                        color: modelData.val ? "#007aff" : "#cbd5e1"

                                        Rectangle {
                                            width: 18
                                            height: 18
                                            radius: 9
                                            y: 2
                                            x: modelData.val ? 20 : 2
                                            color: "#ffffff"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var next = !modelData.val
                                                if (modelData.key === "showClock") lockScreenSettings.showClock = next
                                                else if (modelData.key === "showDate") lockScreenSettings.showDate = next
                                                else if (modelData.key === "showWeekday") lockScreenSettings.showWeekday = next
                                                else if (modelData.key === "showSeconds") lockScreenSettings.showSeconds = next
                                                else if (modelData.key === "showIsland") lockScreenSettings.showIsland = next
                                                else if (modelData.key === "notificationsEnabled") lockScreenSettings.notificationsEnabled = next
                                                else if (modelData.key === "showPreviews") lockScreenSettings.showPreviews = next
                                                else if (modelData.key === "hideSensitive") lockScreenSettings.hideSensitive = next
                                                else if (modelData.key === "showUnreadBadge") lockScreenSettings.showUnreadBadge = next
                                                else if (modelData.key === "showPowerControls") lockScreenSettings.showPowerControls = next
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Power Settings
            Column {
                visible: settingsRoot.activeSection === "power"
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12

                Text {
                    text: "Power"
                    color: "#0f172a"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    width: parent.width
                    height: pwrCapText.implicitHeight + 24
                    radius: 10
                    color: "#f8fafc"
                    border.width: 1
                    border.color: "#e2e8f0"

                    Text {
                        id: pwrCapText
                        anchors.fill: parent
                        anchors.margins: 12
                        text: shellController.powerCapabilitiesSummary()
                        color: "#334155"
                        font.pixelSize: 13
                        lineHeight: 1.45
                        wrapMode: Text.WordWrap
                    }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Restart, Shut Down, and Sleep actions are available from the User Profile menu in the Launcher."
                    color: "#64748b"
                    font.pixelSize: 12
                }
            }

            // System Overview
            Column {
                visible: settingsRoot.activeSection === "system"
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12

                Text {
                    text: "System"
                    color: "#0f172a"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    width: parent.width
                    height: sysInfoText.implicitHeight + 24
                    radius: 10
                    color: "#f8fafc"
                    border.width: 1
                    border.color: "#e2e8f0"

                    Text {
                        id: sysInfoText
                        anchors.fill: parent
                        anchors.margins: 12
                        text: shellController.systemInfoSummary()
                        color: "#334155"
                        font.pixelSize: 13
                        lineHeight: 1.45
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Update Page
            Flickable {
                visible: settingsRoot.activeSection === "update"
                anchors.fill: parent
                anchors.margins: 24
                contentWidth: width
                contentHeight: updateCol.implicitHeight
                clip: true

                Column {
                    id: updateCol
                    width: parent.width
                    spacing: 16

                    Text {
                        text: "System Update"
                        color: "#0f172a"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }

                    // Status Card
                    Rectangle {
                        width: parent.width
                        height: statusRow.implicitHeight + 28
                        radius: 12
                        color: updateChecker.restarting || updateChecker.rebootRequired
                               ? "#fffbeb"
                               : (updateChecker.updateCompleted
                                  ? "#f0fdf4"
                                  : (updateChecker.updateAvailable ? "#eff6ff" : "#f8fafc"))
                        border.width: 1
                        border.color: updateChecker.restarting || updateChecker.rebootRequired
                                      ? "#fde68a"
                                      : (updateChecker.updateCompleted
                                         ? "#bbf7d0"
                                         : (updateChecker.updateAvailable ? "#bfdbfe" : "#e2e8f0"))

                        Row {
                            id: statusRow
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 16
                            spacing: 14

                            Rectangle {
                                width: 12
                                height: 12
                                radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: updateChecker.checking
                                       ? "#94a3b8"
                                       : (updateChecker.restarting || updateChecker.rebootRequired
                                          ? "#d97706"
                                          : (updateChecker.errorMessage.length > 0 && !updateChecker.updating
                                             ? "#dc2626"
                                             : (updateChecker.updateAvailable ? "#2563eb" : "#16a34a")))
                            }

                            Column {
                                width: Math.max(120, parent.width - (updateChecker.updateAvailable && !updateChecker.updating && !updateChecker.restarting ? 302 : (updateChecker.rebootRequired && !updateChecker.restarting ? 286 : 164)))
                                spacing: 3

                                Text {
                                    text: updateChecker.statusText
                                    color: "#0f172a"
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: (updateChecker.updating || updateChecker.restarting || updateChecker.rebootRequired || updateChecker.updateCompleted) && updateChecker.updateStageText.length > 0
                                          ? updateChecker.updateStageText
                                          : ("Last checked: " + updateChecker.lastCheckedText)
                                    color: "#64748b"
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    width: parent.width
                                }
                            }

                            Rectangle {
                                visible: updateChecker.rebootRequired && !updateChecker.restarting && !updateChecker.updating
                                anchors.verticalCenter: parent.verticalCenter
                                width: 112
                                height: 32
                                radius: 8
                                color: restartNowMouse.containsMouse ? "#b45309" : "#d97706"

                                Text {
                                    anchors.centerIn: parent
                                    text: "Restart Now"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: restartNowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: updateChecker.triggerReboot()
                                }
                            }

                            Rectangle {
                                visible: updateChecker.updateAvailable && !updateChecker.updating && !updateChecker.restarting && !updateChecker.rebootRequired
                                anchors.verticalCenter: parent.verticalCenter
                                width: 128
                                height: 32
                                radius: 8
                                color: installMouse.containsMouse ? "#15803d" : "#16a34a"

                                Text {
                                    anchors.centerIn: parent
                                    text: "Download & Update"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: installMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: updateChecker.installUpdate()
                                }
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 126
                                height: 32
                                radius: 8
                                color: (updateChecker.checking || updateChecker.updating || updateChecker.restarting)
                                       ? "#cbd5e1"
                                       : (checkMouse.containsMouse ? "#0066d6" : "#007aff")

                                Text {
                                    anchors.centerIn: parent
                                    text: updateChecker.checking ? "Checking..." : "Check for Updates"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: checkMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !updateChecker.checking && !updateChecker.updating && !updateChecker.restarting
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: updateChecker.checkForUpdates()
                                }
                            }
                        }
                    }

                    // Live download & install progress bar
                    Rectangle {
                        visible: updateChecker.updating || updateChecker.restarting
                        width: parent.width
                        height: 8
                        radius: 4
                        color: "#e2e8f0"

                        Rectangle {
                            width: parent.width * updateChecker.updateProgress
                            height: parent.height
                            radius: 4
                            color: updateChecker.restarting ? "#d97706" : "#007aff"

                            Behavior on width {
                                NumberAnimation { duration: 220 }
                            }
                        }
                    }

                    // Network / Error feedback if any
                    Text {
                        visible: updateChecker.errorMessage.length > 0
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: updateChecker.errorMessage
                        color: "#dc2626"
                        font.pixelSize: 12
                    }

                    // Version & Commit Details
                    Rectangle {
                        width: parent.width
                        height: detailsCol.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: detailsCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 16
                            spacing: 10

                            Row {
                                width: parent.width
                                Text {
                                    width: 160
                                    text: "Installed Build"
                                    color: "#64748b"
                                    font.pixelSize: 13
                                }
                                Text {
                                    text: "v" + updateChecker.installedVersion +
                                          " (" + updateChecker.installedCommitShort + ")"
                                    color: "#0f172a"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                }
                            }

                            Row {
                                width: parent.width
                                Text {
                                    width: 160
                                    text: "Latest on GitHub"
                                    color: "#64748b"
                                    font.pixelSize: 13
                                }
                                Text {
                                    text: updateChecker.latestCommitShort + " (main)"
                                    color: "#0f172a"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                }
                            }

                            Row {
                                width: parent.width
                                visible: updateChecker.latestCommitMessage.length > 0
                                Text {
                                    width: 160
                                    text: "Latest Commit"
                                    color: "#64748b"
                                    font.pixelSize: 13
                                }
                                Text {
                                    width: Math.max(120, parent.width - 160)
                                    wrapMode: Text.WordWrap
                                    text: updateChecker.latestCommitMessage +
                                          (updateChecker.latestCommitDate.length > 0
                                           ? "\n" + updateChecker.latestCommitAuthor + " • " +
                                             updateChecker.latestCommitDate
                                           : "")
                                    color: "#334155"
                                    font.pixelSize: 12
                                    lineHeight: 1.35
                                }
                            }
                        }
                    }

                    // Update log & rollback info
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Updates are verified before installation, with automatic backup restoration on install failure. Logs: " + updateChecker.logFilePath
                        color: "#94a3b8"
                        font.pixelSize: 11
                        lineHeight: 1.35
                    }
                }
            }
        }
    }
}
