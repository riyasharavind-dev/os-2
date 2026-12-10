import QtQuick
import "../components"

/**
 * @brief System Settings window built on the reusable Screen component.
 */
Item {
    id: settingsRoot

    property string activeSection: "update"
    property string searchQuery: ""
    property string wifiPendingSsid: ""
    property bool wifiPendingSecured: false
    property string wifiPendingPassword: ""

    readonly property var sidebarItems: [
        { id: "wifi",          label: "Network & Wi-Fi",    implemented: true },
        { id: "bluetooth",     label: "Bluetooth",          implemented: true },
        { id: "sound",         label: "Sound",              implemented: true },
        { id: "display",       label: "Display",            implemented: false },
        { id: "appearance",    label: "Personalization",    implemented: false },
        { id: "notifications", label: "Notifications",      implemented: false },
        { id: "lockscreen",    label: "Lock Screen",        implemented: true },
        { id: "security",      label: "Privacy & Security", implemented: true },
        { id: "battery",       label: "Battery",            implemented: true },
        { id: "power",         label: "Power",              implemented: true },
        { id: "apps",          label: "Apps",               implemented: false },
        { id: "accounts",      label: "Accounts",           implemented: false },
        { id: "system",        label: "System",             implemented: true },
        { id: "update",        label: "Update",             implemented: true },
        { id: "ecosystem",     label: "Ecosystem",          implemented: false }
    ]

    onActiveSectionChanged: {
        if (activeSection === "wifi") {
            wifiService.refresh()
        }
    }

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
                spacing: 6

                // Search-ready Settings Navigation Box
                Rectangle {
                    width: parent.width
                    height: 30
                    radius: 8
                    color: "#ffffff"
                    border.width: 1
                    border.color: "#cbd5e1"

                    TextInput {
                        anchors.fill: parent
                        anchors.margins: 6
                        color: "#0f172a"
                        font.pixelSize: 12
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        text: settingsRoot.searchQuery
                        onTextChanged: settingsRoot.searchQuery = text

                        Text {
                            visible: parent.text.length === 0
                            text: "Search settings..."
                            color: "#94a3b8"
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                Flickable {
                    width: parent.width
                    height: parent.height - 38
                    contentHeight: navListCol.implicitHeight
                    clip: true

                    Column {
                        id: navListCol
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: settingsRoot.sidebarItems

                            Rectangle {
                                visible: settingsRoot.searchQuery.trim().length === 0 ||
                                         modelData.label.toLowerCase().indexOf(settingsRoot.searchQuery.trim().toLowerCase()) !== -1
                                width: parent.width
                                height: visible ? 30 : 0
                                radius: 8
                                readonly property bool isSelected: settingsRoot.activeSection === modelData.id
                                color: isSelected
                                       ? "#dbeafe"
                                       : (navMouse.containsMouse ? "#e2e8f0" : "transparent")

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    spacing: 8

                                    Rectangle {
                                        width: 7
                                        height: 7
                                        radius: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: parent.parent.isSelected ? "#2563eb" : (modelData.implemented ? "#64748b" : "#cbd5e1")
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: parent.parent.isSelected ? "#1e40af" : (modelData.implemented ? "#334155" : "#94a3b8")
                                        font.pixelSize: 12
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

            // Network & Wi-Fi Settings (Shared with Control Center via wifiService)
            Flickable {
                visible: settingsRoot.activeSection === "wifi"
                anchors.fill: parent
                anchors.margins: 24
                contentHeight: wifiSettingsCol.implicitHeight
                clip: true

                Column {
                    id: wifiSettingsCol
                    width: parent.width
                    spacing: 14

                    Row {
                        width: parent.width
                        Column {
                            width: parent.width - 110
                            spacing: 2
                            Text {
                                text: "Network & Wi-Fi"
                                color: "#0f172a"
                                font.pixelSize: 18
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: wifiService.statusText
                                color: "#64748b"
                                font.pixelSize: 12
                            }
                        }
                        Rectangle {
                            width: 104; height: 32; radius: 8
                            readonly property bool scanAvailable: wifiService.serviceAvailable && wifiService.hardwareAvailable && !wifiService.scanning
                            color: scanAvailable ? "#2563eb" : "#e2e8f0"
                            Text {
                                anchors.centerIn: parent
                                text: wifiService.scanning ? "Scanning..." : (parent.scanAvailable ? "Scan Networks" : "Unavailable")
                                color: parent.scanAvailable ? "#ffffff" : "#64748b"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: parent.scanAvailable
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: wifiService.scanNetworks()
                            }
                        }
                    }

                    // Error Banner
                    Rectangle {
                        visible: wifiService.errorMessage.length > 0
                        width: parent.width
                        height: wifiErrText.implicitHeight + 16
                        radius: 8
                        color: "#fee2e2"
                        border.width: 1
                        border.color: "#fca5a5"
                        Text {
                            id: wifiErrText
                            anchors.fill: parent
                            anchors.margins: 8
                            wrapMode: Text.WordWrap
                            text: wifiService.errorMessage
                            color: "#991b1b"
                            font.pixelSize: 12
                        }
                    }

                    // Wi-Fi Adapter & Toggle Card
                    Rectangle {
                        width: parent.width
                        height: 92
                        radius: 10
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8

                            Row {
                                width: parent.width
                                Column {
                                    width: parent.width - 70
                                    Text { text: "Wi-Fi"; color: "#0f172a"; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Text {
                                        text: wifiService.hardwareAvailable
                                              ? ("Interface: " + wifiService.interfaceName + (wifiService.driverName.length > 0 ? ("  |  Driver: " + wifiService.driverName) : "  |  Driver unavailable") + (wifiService.ipAddress.length > 0 ? ("  |  IP: " + wifiService.ipAddress) : ""))
                                              : "No wireless adapter is exposed to this system. Ethernet connectivity does not provide Wi-Fi scanning. In VirtualBox, attach a wireless adapter through USB passthrough or test with Wi-Fi hardware."
                                        color: "#64748b"
                                        font.pixelSize: 12
                                    }
                                }
                                Rectangle {
                                    width: 64; height: 28; radius: 14
                                    color: wifiService.hardwareAvailable
                                           ? (wifiService.enabled ? "#2563eb" : "#cbd5e1")
                                           : "#e2e8f0"
                                    Text {
                                        anchors.centerIn: parent
                                        text: !wifiService.hardwareAvailable ? "N/A" : (wifiService.enabled ? "On" : "Off")
                                        color: (wifiService.hardwareAvailable && wifiService.enabled) ? "#ffffff" : "#334155"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: wifiService.hardwareAvailable && wifiService.serviceAvailable
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wifiService.setWifiEnabled(!wifiService.enabled)
                                    }
                                }
                            }

                            Text {
                                text: "Ethernet: " + (controlCenter.ethernetConnected ? ("Connected (" + controlCenter.ethernetInterface + ")") : "Not connected") +
                                      "  |  Airplane Mode: " + (controlCenter.airplaneMode ? "On" : "Off") +
                                      (wifiService.macAddress.length > 0 ? ("  |  MAC: " + wifiService.macAddress) : "")
                                color: "#64748b"
                                font.pixelSize: 11
                            }
                        }
                    }

                    // Password Prompt Card
                    Rectangle {
                        visible: settingsRoot.wifiPendingSsid.length > 0
                        width: parent.width
                        height: settingsRoot.wifiPendingSecured ? 116 : 82
                        radius: 10
                        color: "#eff6ff"
                        border.width: 1
                        border.color: "#93c5fd"

                        Column {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8
                            Text {
                                text: settingsRoot.wifiPendingSecured
                                      ? ("Enter password for \"" + settingsRoot.wifiPendingSsid + "\"")
                                      : ("Connect to open network \"" + settingsRoot.wifiPendingSsid + "\"?")
                                color: "#0f172a"
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            Rectangle {
                                visible: settingsRoot.wifiPendingSecured
                                width: parent.width
                                height: 32
                                radius: 6
                                color: "#ffffff"
                                border.width: 1
                                border.color: "#cbd5e1"
                                TextInput {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    color: "#0f172a"
                                    font.pixelSize: 12
                                    echoMode: TextInput.Password
                                    text: settingsRoot.wifiPendingPassword
                                    onTextChanged: settingsRoot.wifiPendingPassword = text
                                }
                            }
                            Row {
                                spacing: 8
                                Rectangle {
                                    width: 78; height: 28; radius: 6; color: "#2563eb"
                                    Text { anchors.centerIn: parent; text: "Connect"; color: "#ffffff"; font.pixelSize: 12 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            wifiService.connectToNetwork(settingsRoot.wifiPendingSsid, settingsRoot.wifiPendingPassword)
                                            settingsRoot.wifiPendingSsid = ""
                                            settingsRoot.wifiPendingPassword = ""
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 72; height: 28; radius: 6; color: "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Cancel"; color: "#334155"; font.pixelSize: 12 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            settingsRoot.wifiPendingSsid = ""
                                            settingsRoot.wifiPendingPassword = ""
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text { text: "Available Networks"; color: "#0f172a"; font.pixelSize: 14; font.weight: Font.DemiBold }

                    Text {
                        visible: wifiService.networks.length === 0 && !wifiService.scanning
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: !wifiService.serviceAvailable
                              ? "NetworkManager is unavailable."
                              : (!wifiService.hardwareAvailable
                                 ? "No wireless adapter is exposed to this system. Ethernet is separate and cannot be used to scan Wi-Fi. In VirtualBox, pass through a wireless adapter to use Wi-Fi here."
                                 : (!wifiService.enabled ? "Turn on Wi-Fi above to view nearby networks." : "No nearby Wi-Fi networks detected."))
                        color: "#64748b"
                        font.pixelSize: 12
                    }

                    Repeater {
                        model: wifiService.networks
                        delegate: Rectangle {
                            width: parent.width
                            height: 46
                            radius: 8
                            color: modelData.inUse ? "#eff6ff" : "#ffffff"
                            border.width: 1
                            border.color: modelData.inUse ? "#3b82f6" : "#e2e8f0"

                            Row {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 10
                                Column {
                                    width: parent.width - 170
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text { text: modelData.ssid; color: "#0f172a"; font.pixelSize: 13; font.weight: Font.Medium }
                                    Text { text: modelData.security + " · Signal " + modelData.signal + "%" + (modelData.saved ? " · Saved" : ""); color: "#64748b"; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    width: 82; height: 26; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                    color: modelData.inUse ? "#fee2e2" : "#2563eb"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.inUse ? "Disconnect" : "Connect"
                                        color: modelData.inUse ? "#991b1b" : "#ffffff"
                                        font.pixelSize: 11
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.inUse) {
                                                wifiService.disconnectCurrent()
                                            } else if (modelData.saved) {
                                                wifiService.connectToNetwork(modelData.ssid, "")
                                            } else {
                                                settingsRoot.wifiPendingSsid = modelData.ssid
                                                settingsRoot.wifiPendingSecured = modelData.secured
                                                settingsRoot.wifiPendingPassword = ""
                                            }
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: modelData.saved
                                    width: 64; height: 26; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                    color: "#f1f5f9"; border.width: 1; border.color: "#cbd5e1"
                                    Text { anchors.centerIn: parent; text: "Forget"; color: "#334155"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wifiService.forgetNetwork(modelData.ssid)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Bluetooth Settings
            Column {
                visible: settingsRoot.activeSection === "bluetooth"
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12
                Text { text: "Bluetooth"; color: "#0f172a"; font.pixelSize: 18; font.weight: Font.DemiBold }
                Text {
                    text: controlCenter.bluetoothAvailable
                          ? (controlCenter.bluetoothEnabled ? "Bluetooth is enabled." : "Bluetooth is turned off.")
                          : "No Bluetooth hardware adapter detected on this system."
                    color: "#64748b"
                    font.pixelSize: 13
                }
            }

            // Planned Future Categories (Honest Placeholders without fake toggles)
            Column {
                visible: settingsRoot.activeSection === "notifications" || settingsRoot.activeSection === "apps" || settingsRoot.activeSection === "accounts" || settingsRoot.activeSection === "ecosystem"
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12
                Text {
                    text: settingsRoot.activeSection === "notifications" ? "Notifications"
                          : (settingsRoot.activeSection === "apps" ? "Apps"
                             : (settingsRoot.activeSection === "accounts" ? "Accounts" : "Ecosystem"))
                    color: "#0f172a"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "This Settings category is planned in the centralized OS Settings architecture and is not yet implemented."
                    color: "#64748b"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    width: parent.width
                }
            }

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
                id: lockScreenConfig
                visible: settingsRoot.activeSection === "lockscreen"
                anchors.fill: parent
                anchors.margins: 24
                contentWidth: width
                contentHeight: lockCfgCol.implicitHeight + 16
                clip: true

                property string previewWallpaperUrl: lockScreenSettings.wallpaperUrl
                onVisibleChanged: {
                    if (visible) {
                        lockScreenSettings.beginEditingSnapshot()
                    } else {
                        lockScreenSettings.cancelEditingSnapshot()
                        previewWallpaperUrl = lockScreenSettings.wallpaperUrl
                    }
                }
                readonly property string previewTime: {
                    if (lockScreenSettings.clockTimeFormat === "24-hour") {
                        return lockScreenSettings.showSeconds
                               ? shellController.clockTime24WithSecondsText
                               : shellController.clockTime24Text
                    }
                    return lockScreenSettings.showSeconds
                           ? shellController.clockTimeWithSecondsText
                           : shellController.clockTimeText
                }
                readonly property string previewDate: {
                    if (lockScreenSettings.clockDateFormat === "day-month")
                        return shellController.clockDateDayFirstText
                    if (lockScreenSettings.clockDateFormat === "long")
                        return shellController.clockDateFullText
                    return shellController.clockDateText
                }
                readonly property real previewClockScale: lockScreenSettings.clockSize === "small"
                                                          ? 0.8
                                                          : (lockScreenSettings.clockSize === "large" ? 1.2 : 1.0)
                readonly property string previewClockFontFamily: lockScreenSettings.clockFontFamily === "serif"
                                                                 ? "Serif"
                                                                 : (lockScreenSettings.clockFontFamily === "monospace"
                                                                    ? "Monospace"
                                                                    : "Sans Serif")

                Column {
                    id: lockCfgCol
                    width: parent.width
                    spacing: 16

                    Row {
                        width: parent.width
                        Text {
                            text: "Lock Screen"
                            color: "#0f172a"
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            width: Math.max(120, parent.width - 180)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Row {
                            spacing: 8
                            Rectangle {
                                width: 80; height: 28; radius: 6
                                color: "#e2e8f0"
                                Text { anchors.centerIn: parent; text: "Cancel"; color: "#334155"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        lockScreenSettings.cancelEditingSnapshot()
                                        lockScreenSettings.beginEditingSnapshot()
                                        lockScreenConfig.previewWallpaperUrl = lockScreenSettings.wallpaperUrl
                                    }
                                }
                            }
                            Rectangle {
                                width: 84; height: 28; radius: 6
                                color: "#2563eb"
                                Text { anchors.centerIn: parent; text: "Apply"; color: "#ffffff"; font.pixelSize: 12; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        lockScreenSettings.wallpaperUrl = lockScreenConfig.previewWallpaperUrl
                                        lockScreenSettings.applyChanges()
                                    }
                                }
                            }
                        }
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

                                // Live Lock Screen Preview (with Depth Effect, Clock, Elements & Privacy)
                                Rectangle {
                                    width: 210
                                    height: 132
                                    radius: 10
                                    color: "#0b0f17"
                                    clip: true
                                    border.width: 1
                                    border.color: "#cbd5e1"

                                    Image {
                                        anchors.fill: parent
                                        source: lockScreenConfig.previewWallpaperUrl
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        color: "#38000000"
                                    }

                                    // Preview Clock (behind Depth Effect subject)
                                    Column {
                                        visible: lockScreenSettings.showClock
                                        anchors.top: parent.top
                                        anchors.topMargin: 14
                                        anchors.left: lockScreenSettings.clockPosition === "left" ? parent.left : undefined
                                        anchors.leftMargin: 14
                                        anchors.horizontalCenter: lockScreenSettings.clockPosition === "top" ? parent.horizontalCenter : undefined
                                        spacing: 1
                                        Text {
                                            visible: lockScreenSettings.showDate || lockScreenSettings.showWeekday
                                            text: (lockScreenSettings.showDate ? lockScreenConfig.previewDate : "") +
                                                  (lockScreenSettings.showWeekday ? (" " + shellController.clockWeekdayText) : "")
                                            color: "#e2e8f0"
                                            font.pixelSize: 8 * lockScreenConfig.previewClockScale
                                            font.family: lockScreenConfig.previewClockFontFamily
                                        }
                                        Text {
                                            text: lockScreenSettings.clockStyle === "editorial"
                                                  ? lockScreenConfig.previewTime.replace(":", "\n")
                                                  : lockScreenConfig.previewTime
                                            color: "#ffffff"
                                            font.pixelSize: (lockScreenSettings.clockStyle === "editorial" ? 24 : 20) *
                                                             lockScreenConfig.previewClockScale
                                            font.bold: true
                                            font.family: lockScreenConfig.previewClockFontFamily
                                            lineHeight: 0.85
                                        }
                                    }

                                    // Preview Depth Effect Foreground Cutout
                                    Image {
                                        anchors.fill: parent
                                        visible: lockScreenSettings.depthEffectEnabled &&
                                                 lockScreenSettings.depthSupported &&
                                                 lockScreenSettings.depthForegroundUrl.length > 0
                                        source: visible ? lockScreenSettings.depthForegroundUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                    }

                                    // Preview Charging Indicator
                                    Rectangle {
                                        visible: lockScreenSettings.showChargingIndicator && batteryMonitor.available
                                        anchors.top: lockScreenSettings.chargingPosition === "top-right" ? parent.top : undefined
                                        anchors.right: lockScreenSettings.chargingPosition === "top-right" ? parent.right : undefined
                                        anchors.bottom: lockScreenSettings.chargingPosition === "bottom-center" ? parent.bottom : undefined
                                        anchors.horizontalCenter: lockScreenSettings.chargingPosition === "bottom-center" ? parent.horizontalCenter : undefined
                                        anchors.margins: 6
                                        width: 44; height: 14; radius: 7
                                        color: "#B31E293B"
                                        Text {
                                            anchors.centerIn: parent
                                            text: batteryMonitor.charging
                                                  ? ("⚡" + batteryMonitor.percentage + "%")
                                                  : (batteryMonitor.full ? "✓ Full" : ("🔋" + batteryMonitor.percentage + "%"))
                                            color: "#ffffff"
                                            font.pixelSize: 8
                                        }
                                    }

                                    // Preview Notification Card
                                    Rectangle {
                                        visible: lockScreenSettings.notificationsEnabled
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        anchors.bottomMargin: 22
                                        height: lockScreenSettings.notificationLayout === "compact" ? 18 : 26
                                        radius: 6
                                        color: "#CC1E293B"
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.leftMargin: 6
                                            text: lockScreenSettings.hideSensitive || !lockScreenSettings.showPreviews
                                                  ? "Notification content hidden"
                                                  : "System: Preview visible"
                                            color: "#f8fafc"
                                            font.pixelSize: 8
                                        }
                                    }

                                    // Preview Control Center Icon
                                    Rectangle {
                                        visible: lockScreenSettings.showControlCenterIcon
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 6
                                        width: 14; height: 14; radius: 7
                                        color: "#66FFFFFF"
                                        Text { anchors.centerIn: parent; text: "🎛"; color: "#ffffff"; font.pixelSize: 8 }
                                    }
                                }

                                Column {
                                    width: Math.max(120, parent.width - 224)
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
                                                readonly property bool isSel: lockScreenConfig.previewWallpaperUrl === modelData.url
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
                                                    onClicked: lockScreenConfig.previewWallpaperUrl = modelData.url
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
                                                           lockScreenConfig.previewWallpaperUrl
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
                                                    lockScreenConfig.previewWallpaperUrl = lockScreenSettings.wallpaperUrl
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
                                    { key: "depthEffectEnabled",          label: "Wallpaper Depth Effect (Subject Over Clock)", val: lockScreenSettings.depthEffectEnabled },
                                    { key: "showControlCenterIcon",       label: "Show Control Center Icon on Lock Screen",     val: lockScreenSettings.showControlCenterIcon },
                                    { key: "allowControlCenterWhenLocked",label: "Allow Quick Controls While Locked",          val: lockScreenSettings.allowControlCenterWhenLocked },
                                    { key: "showChargingIndicator",       label: "Show Charging Indicator",                   val: lockScreenSettings.showChargingIndicator },
                                    { key: "hideSensitive",               label: "Hide Sensitive Notification Content",       val: lockScreenSettings.hideSensitive },
                                    { key: "showUnreadBadge",             label: "Show Unread Notification Badge",            val: lockScreenSettings.showUnreadBadge },
                                    { key: "showPowerControls",           label: "Show Power Controls on Lock Screen",        val: lockScreenSettings.showPowerControls }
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
                                                else if (modelData.key === "depthEffectEnabled") lockScreenSettings.depthEffectEnabled = next
                                                else if (modelData.key === "showControlCenterIcon") lockScreenSettings.showControlCenterIcon = next
                                                else if (modelData.key === "allowControlCenterWhenLocked") lockScreenSettings.allowControlCenterWhenLocked = next
                                                else if (modelData.key === "showChargingIndicator") lockScreenSettings.showChargingIndicator = next
                                                else if (modelData.key === "hideSensitive") lockScreenSettings.hideSensitive = next
                                                else if (modelData.key === "showUnreadBadge") lockScreenSettings.showUnreadBadge = next
                                                else if (modelData.key === "showPowerControls") lockScreenSettings.showPowerControls = next
                                            }
                                        }
                                    }
                                }
                            }

                            // Depth Effect Status + Layout & Appearance Selectors
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Depth Effect Status: " + lockScreenSettings.depthStatusText
                                color: lockScreenSettings.depthEffectEnabled && !lockScreenSettings.depthSupported ? "#b45309" : "#64748b"
                                font.pixelSize: 11
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Clock Style:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.clockStyle === "editorial" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Editorial"; color: lockScreenSettings.clockStyle === "editorial" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.clockStyle = "editorial" }
                                }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.clockStyle === "classic" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Classic"; color: lockScreenSettings.clockStyle === "classic" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.clockStyle = "classic" }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Clock Position:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.clockPosition === "left" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Left"; color: lockScreenSettings.clockPosition === "left" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.clockPosition = "left" }
                                }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.clockPosition === "top" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Top Center"; color: lockScreenSettings.clockPosition === "top" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.clockPosition = "top" }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Clock Font:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [
                                        { key: "sans-serif", label: "Sans" },
                                        { key: "serif", label: "Serif" },
                                        { key: "monospace", label: "Mono" }
                                    ]
                                    Rectangle {
                                        width: 64; height: 26; radius: 6
                                        color: lockScreenSettings.clockFontFamily === modelData.key ? "#2563eb" : "#e2e8f0"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: lockScreenSettings.clockFontFamily === modelData.key ? "#ffffff" : "#334155"
                                            font.pixelSize: 11
                                            font.family: modelData.key === "sans-serif"
                                                         ? "Sans Serif"
                                                         : (modelData.key === "monospace" ? "Monospace" : "Serif")
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: lockScreenSettings.clockFontFamily = modelData.key
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Clock Size:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [
                                        { key: "small", label: "Small" },
                                        { key: "medium", label: "Medium" },
                                        { key: "large", label: "Large" }
                                    ]
                                    Rectangle {
                                        width: 64; height: 26; radius: 6
                                        color: lockScreenSettings.clockSize === modelData.key ? "#2563eb" : "#e2e8f0"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: lockScreenSettings.clockSize === modelData.key ? "#ffffff" : "#334155"
                                            font.pixelSize: 11
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: lockScreenSettings.clockSize = modelData.key
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Time Format:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [
                                        { key: "12-hour", label: "12-hour" },
                                        { key: "24-hour", label: "24-hour" }
                                    ]
                                    Rectangle {
                                        width: 78; height: 26; radius: 6
                                        color: lockScreenSettings.clockTimeFormat === modelData.key ? "#2563eb" : "#e2e8f0"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: lockScreenSettings.clockTimeFormat === modelData.key ? "#ffffff" : "#334155"
                                            font.pixelSize: 11
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: lockScreenSettings.clockTimeFormat = modelData.key
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Date Format:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [
                                        { key: "month-day", label: "Month Day" },
                                        { key: "day-month", label: "Day Month" },
                                        { key: "long", label: "Long" }
                                    ]
                                    Rectangle {
                                        width: 78; height: 26; radius: 6
                                        color: lockScreenSettings.clockDateFormat === modelData.key ? "#2563eb" : "#e2e8f0"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: lockScreenSettings.clockDateFormat === modelData.key ? "#ffffff" : "#334155"
                                            font.pixelSize: 10
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: lockScreenSettings.clockDateFormat = modelData.key
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Charging Pos:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.chargingPosition === "top-right" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Top Right"; color: lockScreenSettings.chargingPosition === "top-right" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.chargingPosition = "top-right" }
                                }
                                Rectangle {
                                    width: 96; height: 26; radius: 6
                                    color: lockScreenSettings.chargingPosition === "bottom-center" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Bottom Center"; color: lockScreenSettings.chargingPosition === "bottom-center" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.chargingPosition = "bottom-center" }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text { text: "Notif Layout:"; color: "#334155"; font.pixelSize: 12; width: 110; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.notificationLayout === "card" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Card"; color: lockScreenSettings.notificationLayout === "card" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.notificationLayout = "card" }
                                }
                                Rectangle {
                                    width: 78; height: 26; radius: 6
                                    color: lockScreenSettings.notificationLayout === "compact" ? "#2563eb" : "#e2e8f0"
                                    Text { anchors.centerIn: parent; text: "Compact"; color: lockScreenSettings.notificationLayout === "compact" ? "#ffffff" : "#334155"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockScreenSettings.notificationLayout = "compact" }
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
                                    text: "Download & Install"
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

                    // Health Check & Rollback Status
                    Rectangle {
                        width: parent.width
                        height: healthInfoCol.implicitHeight + 20
                        radius: 10
                        color: updateChecker.rollbackStatusText.length > 0 ? "#fffbeb" : "#f8fafc"
                        border.width: 1
                        border.color: updateChecker.rollbackStatusText.length > 0 ? "#fde68a" : "#e2e8f0"

                        Column {
                            id: healthInfoCol
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Row {
                                width: parent.width
                                Text { width: 160; text: "Health Status"; color: "#64748b"; font.pixelSize: 12 }
                                Text { text: updateChecker.healthStatusText; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium }
                            }
                            Row {
                                width: parent.width
                                visible: updateChecker.rollbackStatusText.length > 0
                                Text { width: 160; text: "Recovery / Rollback"; color: "#b45309"; font.pixelSize: 12 }
                                Text { width: Math.max(120, parent.width - 160); wrapMode: Text.WordWrap; text: updateChecker.rollbackStatusText; color: "#92400e"; font.pixelSize: 12 }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: historyCol.implicitHeight + 24
                        radius: 10
                        color: "#f8fafc"
                        border.width: 1
                        border.color: "#e2e8f0"

                        Column {
                            id: historyCol
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            Text {
                                text: "Update History"
                                color: "#334155"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WrapAnywhere
                                text: updateChecker.updateHistoryText
                                color: "#64748b"
                                font.pixelSize: 11
                            }
                        }
                    }

                    // Update log & rollback info + inline Log Viewer
                    Row {
                        width: parent.width
                        spacing: 10
                        Text {
                            width: Math.max(120, parent.width - 120)
                            wrapMode: Text.WordWrap
                            text: "Updates are verified before installation, with persistent snapshot rollback on install/health failure. Logs: " + updateChecker.logFilePath
                            color: "#94a3b8"
                            font.pixelSize: 11
                        }
                        Rectangle {
                            width: 108; height: 28; radius: 6
                            color: "#f1f5f9"; border.width: 1; border.color: "#cbd5e1"
                            Text { anchors.centerIn: parent; text: "View Logs"; color: "#334155"; font.pixelSize: 11; font.weight: Font.Medium }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: updateChecker.refreshLogTail()
                            }
                        }
                    }

                    Rectangle {
                        visible: updateChecker.logTailText.length > 0
                        width: parent.width
                        height: 150
                        radius: 8
                        color: "#0f172a"
                        border.width: 1
                        border.color: "#334155"

                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 10
                            contentHeight: logTailLabel.implicitHeight
                            clip: true
                            Text {
                                id: logTailLabel
                                width: parent.width
                                wrapMode: Text.WrapAnywhere
                                text: updateChecker.logTailText
                                color: "#e2e8f0"
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }
}
