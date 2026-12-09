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
        { id: "sound",      label: "Sound" },
        { id: "appearance", label: "Appearance" },
        { id: "lockscreen", label: "Lock Screen" },
        { id: "security",   label: "Security & Privacy" },
        { id: "battery",    label: "Battery" },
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

            // Security & Privacy Page
            Flickable {
                visible: settingsRoot.activeSection === "security"
                anchors.fill: parent
                anchors.margins: 24
                contentWidth: width
                contentHeight: secCol.implicitHeight + 20
                clip: true

                property bool enrollDialogOpen: false

                onVisibleChanged: {
                    if (visible) {
                        biometricAuth.refreshHardwareStatus()
                    } else if (biometricAuth.enrolling) {
                        biometricAuth.cancelEnrollment()
                        enrollDialogOpen = false
                    }
                }

                Column {
                    id: secCol
                    width: parent.width
                    spacing: 16

                    Row {
                        width: parent.width
                        spacing: 12

                        Text {
                            text: "Security & Privacy"
                            color: "#0f172a"
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            visible: biometricAuth.cameraActive
                            width: camBadgeText.implicitWidth + 18
                            height: 24
                            radius: 12
                            color: "#dcfce7"
                            border.width: 1
                            border.color: "#86efac"

                            Text {
                                id: camBadgeText
                                anchors.centerIn: parent
                                text: "Camera Active"
                                color: "#15803d"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    // 1. Authentication Methods
                    Rectangle {
                        width: parent.width
                        height: authMethodsCol.implicitHeight + 24
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: authMethodsCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 8

                            Text {
                                text: "Authentication Methods"
                                color: "#0f172a"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: [
                                    { name: "Password (Linux PAM)", state: "Active (Required Fallback)" },
                                    { name: "Face Unlock", state: biometricAuth.enrolled ? (biometricAuth.faceUnlockEnabled ? "Enabled" : "Enrolled (Disabled)") : "Not Enrolled" },
                                    { name: "Fingerprint", state: "Planned" },
                                    { name: "PIN", state: "Planned" }
                                ]

                                Row {
                                    width: parent.width
                                    Text {
                                        width: 210
                                        text: modelData.name
                                        color: "#334155"
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: modelData.state
                                        color: "#64748b"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                }
                            }
                        }
                    }

                    // 2. Face Recognition
                    Rectangle {
                        width: parent.width
                        height: faceCol.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: faceCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 10

                            Row {
                                width: parent.width
                                Text {
                                    width: parent.width - 130
                                    text: "Face Recognition"
                                    color: "#0f172a"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    visible: biometricAuth.enrolled
                                    width: 126
                                    height: 30
                                    radius: 8
                                    color: biometricAuth.faceUnlockEnabled ? "#16a34a" : "#e2e8f0"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: biometricAuth.setFaceUnlockEnabled(!biometricAuth.faceUnlockEnabled)
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: biometricAuth.faceUnlockEnabled ? "Face Unlock: ON" : "Face Unlock: OFF"
                                        color: biometricAuth.faceUnlockEnabled ? "#ffffff" : "#334155"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Status: " + (biometricAuth.enrolled ? "Enrolled" : "Not set up") +
                                      "  •  Camera: " + (biometricAuth.cameraAvailable ? (biometricAuth.cameraName + " (" + biometricAuth.cameraDevicePath + ")") : "Unavailable") +
                                      "\nSecurity Level: " + biometricAuth.securityLevelText
                                color: "#475569"
                                font.pixelSize: 12
                                lineHeight: 1.4
                            }

                            Text {
                                visible: !biometricAuth.supportsIrDepth && biometricAuth.cameraAvailable
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Notice: Standard RGB webcam detected without IR/depth anti-spoofing. Basic motion liveness is used; password authentication remains primary."
                                color: "#b45309"
                                font.pixelSize: 11
                            }

                            Row {
                                spacing: 10

                                Rectangle {
                                    width: 120
                                    height: 32
                                    radius: 8
                                    color: "#007aff"
                                    Text {
                                        anchors.centerIn: parent
                                        text: biometricAuth.enrolled ? "Re-enroll Face" : "Set Up Face"
                                        color: "#ffffff"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: parent.parent.parent.parent.parent.parent.enrollDialogOpen = true
                                    }
                                }

                                Rectangle {
                                    visible: biometricAuth.enrolled
                                    width: 146
                                    height: 32
                                    radius: 8
                                    color: "#fee2e2"
                                    border.width: 1
                                    border.color: "#fecaca"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Remove Face Data"
                                        color: "#b91c1c"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: biometricAuth.removeEnrollment()
                                    }
                                }

                                Rectangle {
                                    width: 118
                                    height: 32
                                    radius: 8
                                    color: "#e2e8f0"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Check Camera"
                                        color: "#334155"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: biometricAuth.refreshHardwareStatus()
                                    }
                                }
                            }
                        }
                    }

                    // Interactive Face Enrollment Card (user-initiated)
                    Rectangle {
                        visible: parent.parent.enrollDialogOpen
                        width: parent.width
                        height: enrollCol.implicitHeight + 28
                        radius: 12
                        color: "#eff6ff"
                        border.width: 1
                        border.color: "#bfdbfe"

                        Column {
                            id: enrollCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 10

                            Text {
                                text: "Face Enrollment"
                                color: "#0f172a"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: biometricAuth.enrolling
                                      ? (biometricAuth.statusMessage + (biometricAuth.guidanceText.length > 0 ? " — " + biometricAuth.guidanceText : ""))
                                      : (biometricAuth.state === "camera_unavailable" || biometricAuth.state === "auth_failed" || biometricAuth.state === "auth_success"
                                         ? biometricAuth.statusMessage
                                         : "Your camera activates only after you click Start Enrollment. A protected local biometric template is stored in your user profile; raw photographs are never saved.")
                                color: (biometricAuth.state === "camera_unavailable" || biometricAuth.state === "auth_failed") ? "#dc2626" : "#334155"
                                font.pixelSize: 12
                                lineHeight: 1.4
                            }

                            Rectangle {
                                visible: biometricAuth.enrolling
                                width: parent.width
                                height: 6
                                radius: 3
                                color: "#dbeafe"
                                Rectangle {
                                    width: parent.width * biometricAuth.enrollmentProgress
                                    height: parent.height
                                    radius: 3
                                    color: "#2563eb"
                                }
                            }

                            Row {
                                spacing: 10

                                Rectangle {
                                    visible: !biometricAuth.enrolling
                                    width: 132
                                    height: 30
                                    radius: 8
                                    color: "#16a34a"
                                    Text {
                                        anchors.centerIn: parent
                                        text: biometricAuth.state === "camera_unavailable" ? "Retry Camera" : "Start Enrollment"
                                        color: "#ffffff"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: biometricAuth.startEnrollment()
                                    }
                                }

                                Rectangle {
                                    width: 96
                                    height: 30
                                    radius: 8
                                    color: "#e2e8f0"
                                    Text {
                                        anchors.centerIn: parent
                                        text: biometricAuth.enrolling ? "Cancel" : "Close"
                                        color: "#334155"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (biometricAuth.enrolling) {
                                                biometricAuth.cancelEnrollment()
                                            }
                                            parent.parent.parent.parent.parent.parent.enrollDialogOpen = false
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 3. Login Protection
                    Rectangle {
                        width: parent.width
                        height: protCol.implicitHeight + 24
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: protCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 6

                            Text {
                                text: "Login Protection"
                                color: "#0f172a"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Failed Face Unlock Limit: " + biometricAuth.maxFailedAttempts + " attempts (30s temporary delay)\n" +
                                      "Current Failed Attempts: " + biometricAuth.failedAttempts +
                                      (biometricAuth.lockoutRemainingSeconds > 0 ? " (Locked out: " + biometricAuth.lockoutRemainingSeconds + "s)" : "") +
                                      "\nPassword Fallback: Always enabled via Linux PAM"
                                color: "#475569"
                                font.pixelSize: 12
                                lineHeight: 1.4
                            }
                        }
                    }

                    // 4. Camera & Privacy
                    Rectangle {
                        width: parent.width
                        height: privCol.implicitHeight + 24
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: privCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 6

                            Text {
                                text: "Camera & Privacy"
                                color: "#0f172a"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Camera Availability: " + (biometricAuth.cameraAvailable ? "Available" : "Unavailable") +
                                      "\nPermission Status: " + biometricAuth.cameraPermissionStatus +
                                      "\nCamera Indicator: " + (biometricAuth.cameraActive ? "Active now" : "Off (only activated during enrollment or lock screen scan)") +
                                      "\nBiometric Data Handling: Processed locally on-device; protected template stored with 0600 permissions; never transmitted to cloud services."
                                color: "#475569"
                                font.pixelSize: 12
                                lineHeight: 1.4
                            }
                        }
                    }

                    // 5. Security Activity
                    Rectangle {
                        width: parent.width
                        height: actCol.implicitHeight + 24
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: actCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 8

                            Text {
                                text: "Security Activity"
                                color: "#0f172a"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Text {
                                visible: biometricAuth.securityActivity.length === 0
                                text: "No recent security events."
                                color: "#64748b"
                                font.pixelSize: 12
                            }

                            Repeater {
                                model: biometricAuth.securityActivity
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Text {
                                        width: 112
                                        text: modelData.timestamp
                                        color: "#64748b"
                                        font.pixelSize: 11
                                    }
                                    Text {
                                        width: Math.max(120, parent.width - 122)
                                        text: modelData.detail
                                        color: "#334155"
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Sound Page
            Flickable {
                visible: settingsRoot.activeSection === "sound"
                anchors.fill: parent
                anchors.margins: 24
                contentWidth: width
                contentHeight: soundCol.implicitHeight + 24
                clip: true

                onVisibleChanged: {
                    if (visible) audioManager.refresh()
                }

                Column {
                    id: soundCol
                    width: parent.width
                    spacing: 16

                    Text {
                        text: "Sound"
                        color: "#0f172a"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }

                    // 1. Output & Master Volume
                    Rectangle {
                        width: parent.width
                        height: soundOutCol.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: soundOutCol
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            Row {
                                width: parent.width
                                Text {
                                    text: "Output"
                                    color: "#0f172a"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    width: parent.width - 104
                                }
                                Rectangle {
                                    width: 104; height: 28; radius: 6
                                    color: audioManager.serverAvailable && audioManager.hardwareDetected ? "#007aff" : "#94a3b8"
                                    Text { anchors.centerIn: parent; text: "Test Sound"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.Medium }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: audioManager.playTestSound()
                                    }
                                }
                            }

                            // Master Volume Row
                            Row {
                                width: parent.width
                                spacing: 10
                                Rectangle {
                                    width: 34; height: 28; radius: 6
                                    color: audioManager.muted ? "#fee2e2" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: audioManager.muted ? "🔇" : "🔊"; font.pixelSize: 13 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: audioManager.toggleMute() }
                                }
                                Rectangle {
                                    width: 28; height: 28; radius: 6; color: "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "−"; color: "#0f172a"; font.pixelSize: 14 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: audioManager.adjustVolume(-5) }
                                }
                                Rectangle {
                                    id: masterTrack
                                    width: Math.max(100, parent.width - 178)
                                    height: 10
                                    radius: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#cbd5e1"
                                    Rectangle {
                                        width: parent.width * (audioManager.volume / 100.0)
                                        height: parent.height
                                        radius: 5
                                        color: audioManager.muted ? "#94a3b8" : "#007aff"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: function(mouse) {
                                            audioManager.setVolume(Math.round((mouse.x / parent.width) * 100))
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (pressed) audioManager.setVolume(Math.round((mouse.x / parent.width) * 100))
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 28; height: 28; radius: 6; color: "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "+"; color: "#0f172a"; font.pixelSize: 14 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: audioManager.adjustVolume(5) }
                                }
                                Text {
                                    width: 48
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    text: audioManager.serverAvailable ? (audioManager.muted ? "Muted" : (audioManager.volume + "%")) : "--"
                                    color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium
                                }
                            }

                            Text { text: "Output Devices"; color: "#334155"; font.pixelSize: 12; font.weight: Font.Medium }
                            Text {
                                visible: audioManager.outputs.length === 0
                                text: "No output devices detected."
                                color: "#64748b"; font.pixelSize: 12
                            }
                            Repeater {
                                model: audioManager.outputs
                                Rectangle {
                                    width: parent.width; height: 34; radius: 8
                                    color: modelData.active ? "#dbeafe" : "#ffffff"
                                    border.width: 1; border.color: modelData.active ? "#3b82f6" : "#cbd5e1"
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
                                        text: (modelData.active ? "●  " : "○  ") + (modelData.description ? modelData.description : modelData.name)
                                        color: "#0f172a"; font.pixelSize: 12; elide: Text.ElideRight
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: audioManager.selectOutput(modelData.name)
                                    }
                                }
                            }
                        }
                    }

                    // 2. Application Audio Streams
                    Rectangle {
                        width: parent.width
                        height: appAudioCol.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: appAudioCol
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            Text { text: "Application Audio"; color: "#0f172a"; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text {
                                visible: audioManager.streams.length === 0
                                text: "No applications are currently playing audio."
                                color: "#64748b"; font.pixelSize: 12
                            }
                            Repeater {
                                model: audioManager.streams
                                Rectangle {
                                    width: parent.width; height: 54; radius: 8
                                    color: "#ffffff"; border.width: 1; border.color: "#cbd5e1"
                                    Column {
                                        anchors.fill: parent; anchors.margins: 8; spacing: 6
                                        Row {
                                            width: parent.width
                                            Text {
                                                width: parent.width - 70; elide: Text.ElideRight
                                                text: modelData.appName + (modelData.mediaName ? (" — " + modelData.mediaName) : "")
                                                color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium
                                            }
                                            Text {
                                                width: 70; horizontalAlignment: Text.AlignRight
                                                text: modelData.muted ? "Unmute" : (modelData.volume + "% • Mute")
                                                color: "#007aff"; font.pixelSize: 11
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: audioManager.setStreamMuted(modelData.id, !modelData.muted)
                                                }
                                            }
                                        }
                                        Rectangle {
                                            width: parent.width; height: 8; radius: 4; color: "#e2e8f0"
                                            Rectangle {
                                                width: parent.width * (Math.min(100, modelData.volume) / 100.0)
                                                height: parent.height; radius: 4
                                                color: modelData.muted ? "#94a3b8" : "#007aff"
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onPressed: function(mouse) { audioManager.setStreamVolume(modelData.id, Math.round((mouse.x / parent.width) * 100)) }
                                                onPositionChanged: function(mouse) { if (pressed) audioManager.setStreamVolume(modelData.id, Math.round((mouse.x / parent.width) * 100)) }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 3. Audio Information & Service Recovery
                    Rectangle {
                        width: parent.width
                        height: audioInfoCol.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: audioInfoCol
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 6

                            Row {
                                width: parent.width
                                Text { text: "Audio Information"; color: "#0f172a"; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width - 132 }
                                Rectangle {
                                    width: 132; height: 26; radius: 6; color: "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Restart Audio Service"; color: "#0f172a"; font.pixelSize: 11; font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: audioManager.restartAudioServices() }
                                }
                            }
                            Text { text: "Status: " + audioManager.statusText; color: "#334155"; font.pixelSize: 12; wrapMode: Text.WordWrap; width: parent.width }
                            Text {
                                text: "Services: PipeWire=" + (audioManager.pipewireActive ? "Active" : "Inactive") +
                                      " • WirePlumber=" + (audioManager.wireplumberActive ? "Active" : "Inactive") +
                                      " • PulseCompat=" + (audioManager.pulseCompatActive ? "Active" : "Inactive")
                                color: "#475569"; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width
                            }
                            Text {
                                text: "ALSA Hardware: " + (audioManager.hardwareDetected ? audioManager.alsaCards.join(", ") : "None detected (check VirtualBox VM Audio settings)")
                                color: "#475569"; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width
                            }
                            Text {
                                visible: audioManager.errorMessage.length > 0
                                text: audioManager.errorMessage
                                color: "#dc2626"; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width
                            }
                        }
                    }
                }
            }

            // Battery Page
            Flickable {
                visible: settingsRoot.activeSection === "battery"
                anchors.fill: parent
                anchors.margins: 24
                contentWidth: width
                contentHeight: batCol.implicitHeight + 20
                clip: true

                onVisibleChanged: {
                    if (visible) {
                        batteryMonitor.refresh()
                    }
                }

                Column {
                    id: batCol
                    width: parent.width
                    spacing: 16

                    Text {
                        text: "Battery"
                        color: "#0f172a"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }

                    // Battery Status Card
                    Rectangle {
                        width: parent.width
                        height: batStatusRow.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Row {
                            id: batStatusRow
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 16
                            spacing: 16

                            Canvas {
                                width: 42
                                height: 42
                                anchors.verticalCenter: parent.verticalCenter
                                antialiasing: true

                                readonly property bool avail: batteryMonitor.available
                                readonly property int pct: batteryMonitor.percentage
                                readonly property bool chg: batteryMonitor.charging
                                readonly property bool isFull: batteryMonitor.full

                                onAvailChanged: requestPaint()
                                onPctChanged: requestPaint()
                                onChgChanged: requestPaint()
                                onIsFullChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.reset()
                                    var cx = 21
                                    var cy = 21
                                    var r = 16
                                    ctx.strokeStyle = "#cbd5e1"
                                    ctx.lineWidth = 4
                                    ctx.lineCap = "round"
                                    ctx.beginPath()
                                    ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                                    ctx.stroke()

                                    if (avail && pct > 0) {
                                        ctx.strokeStyle = (chg || isFull) ? "#16a34a" : (pct <= 15 ? "#dc2626" : "#2563eb")
                                        ctx.beginPath()
                                        var start = -Math.PI / 2
                                        ctx.arc(cx, cy, r, start, start + Math.PI * 2 * (pct / 100.0), false)
                                        ctx.stroke()
                                    }
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 60
                                spacing: 4

                                Text {
                                    text: batteryMonitor.available
                                          ? (batteryMonitor.percentage + "% — " + batteryMonitor.status)
                                          : "No Battery Detected"
                                    color: "#0f172a"
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: batteryMonitor.available
                                          ? "Telemetry read directly from Linux power supply (/sys/class/power_supply)."
                                          : "This device is running on AC / virtualized power without a hardware battery."
                                    color: "#64748b"
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }

                    // Hardware Telemetry (shown only when supported/exposed by hardware)
                    Rectangle {
                        visible: batteryMonitor.available
                        width: parent.width
                        height: batDetailsCol.implicitHeight + 28
                        radius: 12
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: batDetailsCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 16
                            spacing: 8

                            Text {
                                text: "Hardware Details"
                                color: "#0f172a"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Row {
                                visible: batteryMonitor.manufacturer.length > 0
                                width: parent.width
                                Text { width: 150; text: "Manufacturer"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: batteryMonitor.manufacturer; color: "#0f172a"; font.pixelSize: 12 }
                            }
                            Row {
                                visible: batteryMonitor.modelName.length > 0
                                width: parent.width
                                Text { width: 150; text: "Model"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: batteryMonitor.modelName; color: "#0f172a"; font.pixelSize: 12 }
                            }
                            Row {
                                visible: batteryMonitor.technology.length > 0
                                width: parent.width
                                Text { width: 150; text: "Technology"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: batteryMonitor.technology; color: "#0f172a"; font.pixelSize: 12 }
                            }
                            Row {
                                visible: batteryMonitor.healthSummary.length > 0
                                width: parent.width
                                Text { width: 150; text: "Battery Health"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: batteryMonitor.healthSummary; color: "#0f172a"; font.pixelSize: 12 }
                            }
                            Row {
                                visible: batteryMonitor.powerDrawText.length > 0
                                width: parent.width
                                Text { width: 150; text: "Power Draw"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: batteryMonitor.powerDrawText; color: "#0f172a"; font.pixelSize: 12 }
                            }
                            Row {
                                visible: batteryMonitor.cycleCount >= 0
                                width: parent.width
                                Text { width: 150; text: "Cycle Count"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: String(batteryMonitor.cycleCount); color: "#0f172a"; font.pixelSize: 12 }
                            }
                        }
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

                    Text {
                        visible: (updateChecker.updating || updateChecker.restarting) && updateChecker.downloadSizeText.length > 0
                        text: "Downloaded: " + updateChecker.downloadSizeText
                        color: "#475569"
                        font.pixelSize: 12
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
                                visible: updateChecker.updateAvailable || updateChecker.updating || updateChecker.estimatedSizeText.length > 0
                                Text {
                                    width: 160
                                    text: "Download Size"
                                    color: "#64748b"
                                    font.pixelSize: 13
                                }
                                Text {
                                    text: updateChecker.estimatedSizeText.length > 0
                                          ? updateChecker.estimatedSizeText
                                          : "Source delta + pending OS packages (calculated on download)"
                                    color: "#0f172a"
                                    font.pixelSize: 12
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
