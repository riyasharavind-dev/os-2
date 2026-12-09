import QtQuick
import QtQuick.Controls

/**
 * @brief Right-edge Control Center panel matching NotificationCenter's exact
 *        dimensions, glass gradient, corner radius, borders, and animations.
 */
Rectangle {
    id: panelRoot

    property bool open: false
    property string activeSubView: ""
    property bool editMode: false

    signal closeRequested()

    width: 340
    radius: 18
    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.topMargin: 58
    anchors.bottomMargin: 62
    anchors.rightMargin: open ? 16 : -(width + 24)

    Behavior on anchors.rightMargin {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    onOpenChanged: {
        if (open) {
            controlCenter.refresh()
        } else {
            activeSubView = ""
            editMode = false
        }
    }

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#99E4EFFB" }
        GradientStop { position: 1.0; color: "#80D2E3F7" }
    }

    border.width: 1
    border.color: "#8CFFFFFF"

    // Subtle outer border matching NotificationCenter
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: parent.radius + 1
        color: "transparent"
        border.width: 1
        border.color: "#220f172a"
        z: -1
    }

    // Consume clicks inside panel
    MouseArea {
        anchors.fill: parent
    }

    function isActionActive(actionId) {
        if (actionId === "wifi") return controlCenter.wifiEnabled
        if (actionId === "bluetooth") return controlCenter.bluetoothEnabled
        if (actionId === "airplane") return controlCenter.airplaneMode
        if (actionId === "hotspot") return controlCenter.hotspotActive
        if (actionId === "vpn") return controlCenter.vpnActive
        if (actionId === "ethernet") return controlCenter.ethernetConnected
        if (actionId === "darkmode") return controlCenter.darkMode
        if (actionId === "nightlight") return controlCenter.nightLight
        if (actionId === "autorotate") return controlCenter.autoRotate
        if (actionId === "audio") return controlCenter.audioAvailable && !controlCenter.muted
        if (actionId === "micmute") return controlCenter.micMuted
        if (actionId === "batterysaver") return controlCenter.batterySaver
        if (actionId === "powermode") return controlCenter.powerMode === "performance"
        if (actionId === "cameraprivacy") return controlCenter.cameraPrivacy
        if (actionId === "dnd") return controlCenter.doNotDisturb
        if (actionId === "focus") return controlCenter.focusMode
        if (actionId === "recording") return controlCenter.recording
        return false
    }

    function isActionAvailable(actionId) {
        if (actionId === "wifi") return controlCenter.wifiAvailable
        if (actionId === "bluetooth") return controlCenter.bluetoothAvailable
        if (actionId === "airplane") return controlCenter.wifiAvailable || controlCenter.bluetoothAvailable
        if (actionId === "hotspot") return controlCenter.hotspotAvailable
        if (actionId === "vpn") return controlCenter.vpnAvailable
        if (actionId === "ethernet") return controlCenter.ethernetConnected
        if (actionId === "cast") return controlCenter.castAvailable
        if (actionId === "nearby") return controlCenter.nearbySharingAvailable
        if (actionId === "nightlight") return controlCenter.nightLightAvailable
        if (actionId === "autorotate") return controlCenter.autoRotateAvailable
        if (actionId === "audio") return controlCenter.audioAvailable
        if (actionId === "micmute") return controlCenter.micAvailable
        if (actionId === "batterysaver" || actionId === "powermode") return controlCenter.powerModeAvailable
        if (actionId === "cameraprivacy") return controlCenter.cameraAvailable
        if (actionId === "location") return controlCenter.locationAvailable
        if (actionId === "recording") return controlCenter.recordingAvailable
        return true
    }

    function actionSubtitle(actionId) {
        if (actionId === "wifi") {
            if (!controlCenter.wifiAvailable) return "Unavailable"
            if (!controlCenter.wifiEnabled) return "Off"
            return controlCenter.wifiConnected ? controlCenter.wifiSsid : "On"
        }
        if (actionId === "bluetooth") {
            if (!controlCenter.bluetoothAvailable) return "Unavailable"
            return controlCenter.bluetoothEnabled ? "On" : "Off"
        }
        if (actionId === "airplane") return controlCenter.airplaneMode ? "On" : "Off"
        if (actionId === "hotspot") return controlCenter.hotspotAvailable ? (controlCenter.hotspotActive ? "Active" : "Off") : "Unavailable"
        if (actionId === "vpn") return controlCenter.vpnAvailable ? (controlCenter.vpnActive ? controlCenter.vpnName : "Off") : "No VPN"
        if (actionId === "ethernet") return controlCenter.ethernetConnected ? controlCenter.ethernetInterface : "Disconnected"
        if (actionId === "cast") return controlCenter.castAvailable ? "Ready" : "Unavailable"
        if (actionId === "nearby") return controlCenter.nearbySharingAvailable ? "Ready" : "Unavailable"
        if (actionId === "darkmode") return controlCenter.darkMode ? "Dark" : "Light"
        if (actionId === "nightlight") return controlCenter.nightLightAvailable ? (controlCenter.nightLight ? "On" : "Off") : "Unavailable"
        if (actionId === "autorotate") return controlCenter.autoRotateAvailable ? (controlCenter.autoRotate ? "On" : "Off") : "No Sensor"
        if (actionId === "audio") return controlCenter.audioAvailable ? (controlCenter.muted ? "Muted" : controlCenter.volume + "%") : "Unavailable"
        if (actionId === "micmute") return controlCenter.micAvailable ? (controlCenter.micMuted ? "Muted" : "Active") : "Unavailable"
        if (actionId === "batterysaver") return controlCenter.powerModeAvailable ? (controlCenter.batterySaver ? "On" : "Off") : "Unavailable"
        if (actionId === "powermode") return controlCenter.powerModeAvailable ? controlCenter.powerMode : "Unavailable"
        if (actionId === "cameraprivacy") return controlCenter.cameraAvailable ? (controlCenter.cameraPrivacy ? "Blocked" : "Allowed") : "No Camera"
        if (actionId === "location") return controlCenter.locationAvailable ? "Available" : "Unavailable"
        if (actionId === "dnd") return controlCenter.doNotDisturb ? "On" : "Off"
        if (actionId === "focus") return controlCenter.focusMode ? "On" : "Off"
        if (actionId === "lock") return "Session"
        if (actionId === "screenshot") return "Capture"
        if (actionId === "recording") return controlCenter.recordingAvailable ? (controlCenter.recording ? "Recording" : "Ready") : "Unavailable"
        return "Open"
    }

    function triggerAction(actionId) {
        if (actionId === "wifi") { controlCenter.setWifiEnabled(!controlCenter.wifiEnabled); return }
        if (actionId === "bluetooth") { controlCenter.setBluetoothEnabled(!controlCenter.bluetoothEnabled); return }
        if (actionId === "airplane") { controlCenter.setAirplaneMode(!controlCenter.airplaneMode); return }
        if (actionId === "hotspot") { controlCenter.setHotspotActive(!controlCenter.hotspotActive); return }
        if (actionId === "vpn") { controlCenter.toggleVpn(); return }
        if (actionId === "ethernet") {
            controlCenter.triggerUnsupportedAction("Ethernet", controlCenter.ethernetConnected ? ("Connected on " + controlCenter.ethernetInterface) : "No active wired link")
            return
        }
        if (actionId === "cast") { controlCenter.triggerUnsupportedAction("Wireless Display", "No Miracast/Cast daemon installed"); return }
        if (actionId === "nearby") { controlCenter.triggerUnsupportedAction("Nearby Sharing", "No Nearby Sharing service installed"); return }
        if (actionId === "darkmode") { controlCenter.setDarkMode(!controlCenter.darkMode); return }
        if (actionId === "nightlight") { controlCenter.setNightLight(!controlCenter.nightLight); return }
        if (actionId === "autorotate") { controlCenter.setAutoRotate(!controlCenter.autoRotate); return }
        if (actionId === "audio") { openSubView("audio"); return }
        if (actionId === "micmute") { controlCenter.setMicMuted(!controlCenter.micMuted); return }
        if (actionId === "batterysaver") { controlCenter.setBatterySaver(!controlCenter.batterySaver); return }
        if (actionId === "powermode") { openSubView("battery"); return }
        if (actionId === "cameraprivacy") { controlCenter.setCameraPrivacy(!controlCenter.cameraPrivacy); return }
        if (actionId === "location") { controlCenter.triggerUnsupportedAction("Location Access", "geoclue service not installed"); return }
        if (actionId === "dnd") { controlCenter.setDoNotDisturb(!controlCenter.doNotDisturb); return }
        if (actionId === "focus") { controlCenter.setFocusMode(!controlCenter.focusMode); return }
        if (actionId === "lock") { panelRoot.closeRequested(); controlCenter.lockScreen(); return }
        if (actionId === "screenshot") { panelRoot.closeRequested(); controlCenter.captureScreenshot(); return }
        if (actionId === "recording") { controlCenter.toggleScreenRecording(); return }
        if (actionId === "displaysettings") { panelRoot.closeRequested(); controlCenter.requestOpenSettings("display"); return }
        if (actionId === "keyboard") { panelRoot.closeRequested(); controlCenter.requestOpenSettings("system"); return }
        if (actionId === "accessibility") { panelRoot.closeRequested(); controlCenter.requestOpenSettings("appearance"); return }
        if (actionId === "notifications") { panelRoot.closeRequested(); controlCenter.requestOpenNotifications(); return }
    }

    function openSubView(viewName) {
        if (viewName === "wifi") controlCenter.refreshWifiNetworks()
        else if (viewName === "bluetooth") controlCenter.refreshBluetoothDevices()
        activeSubView = viewName
    }

    function iconGlyph(iconName) {
        if (iconName === "wifi") return "📶"
        if (iconName === "bluetooth") return "ᛒ"
        if (iconName === "airplane") return "✈"
        if (iconName === "hotspot") return "📡"
        if (iconName === "vpn") return "🛡"
        if (iconName === "ethernet") return "🔌"
        if (iconName === "cast") return "📺"
        if (iconName === "share") return "⇄"
        if (iconName === "moon") return "🌙"
        if (iconName === "sun") return "☀"
        if (iconName === "rotate") return "↻"
        if (iconName === "speaker") return "🔊"
        if (iconName === "mic") return "🎙"
        if (iconName === "battery") return "🔋"
        if (iconName === "bolt") return "⚡"
        if (iconName === "camera") return "📷"
        if (iconName === "pin") return "📍"
        if (iconName === "bell") return "🔕"
        if (iconName === "focus") return "◎"
        if (iconName === "lock") return "🔒"
        if (iconName === "screenshot") return "✂"
        if (iconName === "record") return "⏺"
        if (iconName === "display") return "🖥"
        if (iconName === "keyboard") return "⌨"
        if (iconName === "accessibility") return "♿"
        if (iconName === "notifications") return "🔔"
        return "•"
    }

    // Header
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 14
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 28

        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            spacing: 8

            Rectangle {
                visible: panelRoot.activeSubView.length > 0 || panelRoot.editMode
                width: 24; height: 24; radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: backMouse.containsMouse ? "#330f172a" : "#1C0f172a"
                Text { anchors.centerIn: parent; text: "←"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Bold }
                MouseArea {
                    id: backMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        panelRoot.activeSubView = ""
                        panelRoot.editMode = false
                    }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: panelRoot.editMode
                      ? "Edit Quick Actions"
                      : (panelRoot.activeSubView === "wifi" ? "Wi-Fi Networks"
                         : (panelRoot.activeSubView === "bluetooth" ? "Bluetooth"
                            : (panelRoot.activeSubView === "audio" ? "Sound & Devices"
                               : (panelRoot.activeSubView === "battery" ? "Battery & Power" : "Control Center"))))
                color: "#0f172a"
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            spacing: 6

            Rectangle {
                visible: panelRoot.activeSubView.length === 0 && !panelRoot.editMode
                width: batPillText.implicitWidth + 14
                height: 22
                radius: 11
                color: batPillMouse.containsMouse ? "#330f172a" : "#1C0f172a"
                Text {
                    id: batPillText
                    anchors.centerIn: parent
                    text: batteryMonitor.available ? (batteryMonitor.percentage + "%" + (batteryMonitor.charging ? " ⚡" : "")) : "AC"
                    color: "#1e293b"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: batPillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: panelRoot.openSubView("battery")
                }
            }

            Rectangle {
                width: editLabel.implicitWidth + 16
                height: 22
                radius: 11
                color: editMouse.containsMouse ? "#330f172a" : "#1C0f172a"
                Text {
                    id: editLabel
                    anchors.centerIn: parent
                    text: panelRoot.editMode ? "Done" : "Edit"
                    color: "#1e293b"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: editMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        panelRoot.activeSubView = ""
                        panelRoot.editMode = !panelRoot.editMode
                    }
                }
            }
        }
    }

    // Honest Hardware / Error Feedback Banner
    Rectangle {
        id: feedbackBanner
        visible: controlCenter.lastFeedback.length > 0
        anchors.top: headerBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        height: visible ? (fbText.implicitHeight + 14) : 0
        radius: 10
        color: "#D9FEF2F2"
        border.width: 1
        border.color: "#FCA5A5"

        Text {
            id: fbText
            anchors.left: parent.left
            anchors.right: fbClose.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 10
            anchors.rightMargin: 6
            text: controlCenter.lastFeedback
            color: "#991B1B"
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Text {
            id: fbClose
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: 10
            text: "✕"
            color: "#991B1B"
            font.pixelSize: 11
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: controlCenter.clearFeedback()
            }
        }
    }

    // Main Scrollable Area
    Flickable {
        id: bodyFlick
        anchors.top: feedbackBanner.visible ? feedbackBanner.bottom : headerBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: 10
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 12
        clip: true
        contentWidth: width
        contentHeight: mainContentCol.implicitHeight + 12

        Column {
            id: mainContentCol
            width: parent.width
            spacing: 10

            // ==================== MAIN CONTROL CENTER VIEW ====================
            Column {
                visible: panelRoot.activeSubView === "" && !panelRoot.editMode
                width: parent.width
                spacing: 10

                // Quick Actions 2-Column Grid
                Grid {
                    width: parent.width
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: controlCenter.activeActions

                        Rectangle {
                            id: tile
                            width: (parent.width - 8) / 2
                            height: 58
                            radius: 15

                            readonly property string aid: modelData.id
                            readonly property bool active: panelRoot.isActionActive(aid)
                            readonly property bool avail: panelRoot.isActionAvailable(aid)
                            readonly property bool hasSub: Boolean(modelData.expandable)

                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop {
                                    position: 0.0
                                    color: tile.active
                                           ? (tileMouse.containsMouse ? "#E61E88FF" : "#D9007AFF")
                                           : (tileMouse.containsMouse ? "#EBF6FAFF" : "#D4EDF5FE")
                                }
                                GradientStop {
                                    position: 1.0
                                    color: tile.active
                                           ? (tileMouse.containsMouse ? "#E6006BE6" : "#CC0062CC")
                                           : (tileMouse.containsMouse ? "#E0E6F1FC" : "#BFE0EEFC")
                                }
                            }
                            border.width: 1
                            border.color: tile.active ? "#80FFFFFF" : "#A6FFFFFF"
                            opacity: tile.avail ? 1.0 : 0.65

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 8

                                Rectangle {
                                    width: 28; height: 28; radius: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: tile.active ? "#33FFFFFF" : "#1A0f172a"
                                    Text {
                                        anchors.centerIn: parent
                                        text: panelRoot.iconGlyph(modelData.icon)
                                        color: tile.active ? "#ffffff" : "#0f172a"
                                        font.pixelSize: 13
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 36 - (tile.hasSub ? 20 : 0)
                                    spacing: 1
                                    Text {
                                        width: parent.width
                                        text: modelData.label
                                        color: tile.active ? "#ffffff" : "#0f172a"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        text: panelRoot.actionSubtitle(tile.aid)
                                        color: tile.active ? "#E6FFFFFF" : "#475569"
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    visible: tile.hasSub
                                    width: 18; height: 28; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: subMouse.containsMouse ? (tile.active ? "#33FFFFFF" : "#1A0f172a") : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "›"
                                        color: tile.active ? "#ffffff" : "#334155"
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                    MouseArea {
                                        id: subMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (tile.aid === "wifi") panelRoot.openSubView("wifi")
                                            else if (tile.aid === "bluetooth") panelRoot.openSubView("bluetooth")
                                            else if (tile.aid === "audio") panelRoot.openSubView("audio")
                                            else panelRoot.openSubView("battery")
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                anchors.rightMargin: tile.hasSub ? 22 : 0
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panelRoot.triggerAction(tile.aid)
                            }
                        }
                    }
                }

                // Sliders Card (Brightness & Volume)
                Rectangle {
                    width: parent.width
                    height: slidersCol.implicitHeight + 22
                    radius: 15
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#D4EDF5FE" }
                        GradientStop { position: 1.0; color: "#BFE0EEFC" }
                    }
                    border.width: 1
                    border.color: "#A6FFFFFF"

                    Column {
                        id: slidersCol
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: 10

                        // Brightness
                        Column {
                            width: parent.width
                            spacing: 4
                            Row {
                                width: parent.width
                                Text {
                                    text: "☀  Display Brightness"
                                    color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold
                                    width: parent.width - 70
                                }
                                Text {
                                    text: controlCenter.brightnessAvailable ? (controlCenter.brightness + "%") : "Unavailable"
                                    color: controlCenter.brightnessAvailable ? "#334155" : "#94a3b8"
                                    font.pixelSize: 11
                                    horizontalAlignment: Text.AlignRight
                                    width: 70
                                }
                            }
                            Slider {
                                width: parent.width
                                height: 22
                                from: 5; to: 100; stepSize: 1
                                value: controlCenter.brightness
                                enabled: controlCenter.brightnessAvailable
                                onMoved: controlCenter.setBrightness(Math.round(value))
                            }
                        }

                        // Volume
                        Column {
                            width: parent.width
                            spacing: 4
                            readonly property bool audioReady: (typeof audioManager !== "undefined") ? audioManager.serverAvailable : controlCenter.audioAvailable
                            readonly property bool isMuted: (typeof audioManager !== "undefined") ? audioManager.muted : controlCenter.muted
                            readonly property int curVol: (typeof audioManager !== "undefined") ? audioManager.volume : controlCenter.volume
                            Row {
                                width: parent.width
                                Text {
                                    text: (parent.parent.isMuted ? "🔇" : "🔊") + "  Sound Volume"
                                    color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold
                                    width: parent.width - 70
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (typeof audioManager !== "undefined") audioManager.toggleMute()
                                            else controlCenter.setMuted(!controlCenter.muted)
                                        }
                                    }
                                }
                                Text {
                                    text: parent.parent.audioReady
                                          ? (parent.parent.isMuted ? "Muted" : (parent.parent.curVol + "%"))
                                          : "Unavailable"
                                    color: parent.parent.audioReady ? "#334155" : "#94a3b8"
                                    font.pixelSize: 11
                                    horizontalAlignment: Text.AlignRight
                                    width: 70
                                }
                            }
                            Slider {
                                width: parent.width
                                height: 22
                                from: 0; to: 100; stepSize: 1
                                value: parent.curVol
                                enabled: parent.audioReady
                                onMoved: {
                                    if (typeof audioManager !== "undefined") audioManager.setVolume(Math.round(value))
                                    else controlCenter.setVolume(Math.round(value))
                                }
                            }
                        }
                    }
                }

                // Media Playback Card
                Rectangle {
                    width: parent.width
                    height: mediaCol.implicitHeight + 20
                    radius: 15
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#D4EDF5FE" }
                        GradientStop { position: 1.0; color: "#BFE0EEFC" }
                    }
                    border.width: 1
                    border.color: "#A6FFFFFF"

                    Row {
                        id: mediaCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        readonly property bool mAvail: (typeof audioManager !== "undefined") ? audioManager.mediaAvailable : controlCenter.mediaAvailable
                        readonly property bool mPlaying: (typeof audioManager !== "undefined") ? audioManager.mediaPlaying : controlCenter.mediaPlaying
                        readonly property string mTitle: (typeof audioManager !== "undefined") ? audioManager.mediaTitle : controlCenter.mediaTitle
                        readonly property string mApp: (typeof audioManager !== "undefined") ? audioManager.mediaApp : controlCenter.mediaArtist
                        readonly property bool mCanSkip: (typeof audioManager !== "undefined") ? audioManager.mediaCanSkip : true

                        Column {
                            width: parent.width - 94
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                width: parent.width
                                text: mediaCol.mAvail
                                      ? (mediaCol.mTitle.length > 0 ? mediaCol.mTitle : "Media Playing")
                                      : "No Active Media"
                                color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: mediaCol.mAvail
                                      ? (mediaCol.mApp.length > 0 ? mediaCol.mApp : "Active Media")
                                      : "Start audio or video playback to control"
                                color: "#475569"; font.pixelSize: 11; elide: Text.ElideRight
                            }
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            opacity: mediaCol.mAvail ? 1.0 : 0.4
                            Repeater {
                                model: [
                                    { label: "⏮", act: "prev", show: mediaCol.mCanSkip },
                                    { label: mediaCol.mPlaying ? "⏸" : "▶", act: "play", show: true },
                                    { label: "⏭", act: "next", show: mediaCol.mCanSkip }
                                ]
                                Rectangle {
                                    visible: modelData.show
                                    width: 26; height: 26; radius: 13
                                    color: mMouse.containsMouse ? "#330f172a" : "#1A0f172a"
                                    Text { anchors.centerIn: parent; text: modelData.label; color: "#0f172a"; font.pixelSize: 11 }
                                    MouseArea {
                                        id: mMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (typeof audioManager !== "undefined") {
                                                if (modelData.act === "prev") audioManager.mediaPrevious()
                                                else if (modelData.act === "play") audioManager.mediaPlayPause()
                                                else audioManager.mediaNext()
                                            } else {
                                                if (modelData.act === "prev") controlCenter.mediaPrevious()
                                                else if (modelData.act === "play") controlCenter.mediaPlayPause()
                                                else controlCenter.mediaNext()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // System & Display Shortcuts Card
                Rectangle {
                    width: parent.width
                    height: sysCol.implicitHeight + 20
                    radius: 15
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "#D4EDF5FE" }
                        GradientStop { position: 1.0; color: "#BFE0EEFC" }
                    }
                    border.width: 1
                    border.color: "#A6FFFFFF"

                    Column {
                        id: sysCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Text { text: "System & Settings Shortcuts"; color: "#475569"; font.pixelSize: 11; font.weight: Font.DemiBold }

                        Grid {
                            width: parent.width
                            columns: 2
                            columnSpacing: 6
                            rowSpacing: 6

                            Repeater {
                                model: [
                                    { label: "Display & Monitors", target: "display" },
                                    { label: "Battery & Power", target: "battery" },
                                    { label: "Security & Privacy", target: "security" },
                                    { label: "Lock Screen", target: "lock" },
                                    { label: "Notifications", target: "notifications" },
                                    { label: "System & Keyboard", target: "system" }
                                ]
                                Rectangle {
                                    width: (parent.width - 6) / 2
                                    height: 28
                                    radius: 8
                                    color: scMouse.containsMouse ? "#260f172a" : "#140f172a"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: "#0f172a"; font.pixelSize: 11; font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        id: scMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            panelRoot.closeRequested()
                                            if (modelData.target === "lock") controlCenter.lockScreen()
                                            else if (modelData.target === "notifications") controlCenter.requestOpenNotifications()
                                            else controlCenter.requestOpenSettings(modelData.target)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== WI-FI SUB-VIEW ====================
            Column {
                visible: panelRoot.activeSubView === "wifi"
                width: parent.width
                spacing: 8

                Rectangle {
                    width: parent.width; height: 42; radius: 13
                    color: "#D4EDF5FE"; border.width: 1; border.color: "#A6FFFFFF"
                    Row {
                        anchors.fill: parent; anchors.margins: 10
                        Text {
                            text: controlCenter.wifiAvailable ? ("Wi-Fi: " + (controlCenter.wifiEnabled ? "On" : "Off")) : "No Wi-Fi Adapter Detected"
                            color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 70
                        }
                        Rectangle {
                            visible: controlCenter.wifiAvailable
                            width: 64; height: 24; radius: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: controlCenter.wifiEnabled ? "#007aff" : "#94a3b8"
                            Text { anchors.centerIn: parent; text: controlCenter.wifiEnabled ? "Turn Off" : "Turn On"; color: "#ffffff"; font.pixelSize: 11 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: controlCenter.setWifiEnabled(!controlCenter.wifiEnabled)
                            }
                        }
                    }
                }

                Repeater {
                    model: controlCenter.wifiNetworks
                    Rectangle {
                        width: parent.width; height: 42; radius: 12
                        color: netMouse.containsMouse ? "#EBF6FAFF" : "#D4EDF5FE"
                        border.width: 1; border.color: modelData.inUse ? "#007aff" : "#A6FFFFFF"
                        Row {
                            anchors.fill: parent; anchors.margins: 10
                            Column {
                                width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                                Text { text: modelData.ssid; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width }
                                Text { text: (modelData.inUse ? "Connected • " : "") + modelData.security + " • " + modelData.signal + "%"; color: "#475569"; font.pixelSize: 10 }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.inUse ? "✓" : "Connect"
                                color: "#007aff"; font.pixelSize: 11; font.weight: Font.DemiBold
                            }
                        }
                        MouseArea {
                            id: netMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: if (!modelData.inUse) controlCenter.connectWifi(modelData.ssid, "")
                        }
                    }
                }
            }

            // ==================== BLUETOOTH SUB-VIEW ====================
            Column {
                visible: panelRoot.activeSubView === "bluetooth"
                width: parent.width
                spacing: 8

                Rectangle {
                    width: parent.width; height: 42; radius: 13
                    color: "#D4EDF5FE"; border.width: 1; border.color: "#A6FFFFFF"
                    Row {
                        anchors.fill: parent; anchors.margins: 10
                        Text {
                            text: controlCenter.bluetoothAvailable ? ("Bluetooth: " + (controlCenter.bluetoothEnabled ? "On" : "Off")) : "No Bluetooth Adapter Detected"
                            color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 70
                        }
                        Rectangle {
                            visible: controlCenter.bluetoothAvailable
                            width: 64; height: 24; radius: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: controlCenter.bluetoothEnabled ? "#007aff" : "#94a3b8"
                            Text { anchors.centerIn: parent; text: controlCenter.bluetoothEnabled ? "Turn Off" : "Turn On"; color: "#ffffff"; font.pixelSize: 11 }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: controlCenter.setBluetoothEnabled(!controlCenter.bluetoothEnabled)
                            }
                        }
                    }
                }

                Repeater {
                    model: controlCenter.bluetoothDevices
                    Rectangle {
                        width: parent.width; height: 42; radius: 12
                        color: btMouse.containsMouse ? "#EBF6FAFF" : "#D4EDF5FE"
                        border.width: 1; border.color: modelData.connected ? "#007aff" : "#A6FFFFFF"
                        Row {
                            anchors.fill: parent; anchors.margins: 10
                            Column {
                                width: parent.width - 74; anchors.verticalCenter: parent.verticalCenter
                                Text { text: modelData.name; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width }
                                Text { text: modelData.mac; color: "#475569"; font.pixelSize: 10 }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.connected ? "Disconnect" : "Connect"
                                color: "#007aff"; font.pixelSize: 11; font.weight: Font.DemiBold
                            }
                        }
                        MouseArea {
                            id: btMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: controlCenter.connectBluetoothDevice(modelData.mac, !modelData.connected)
                        }
                    }
                }
            }

            // ==================== AUDIO DEVICES & STREAMS SUB-VIEW ====================
            Column {
                visible: panelRoot.activeSubView === "audio"
                width: parent.width
                spacing: 8

                Rectangle {
                    width: parent.width; height: audioStatusCol.implicitHeight + 16; radius: 12
                    color: "#D4EDF5FE"; border.width: 1; border.color: "#A6FFFFFF"
                    Column {
                        id: audioStatusCol
                        anchors.fill: parent; anchors.margins: 8; spacing: 6
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: (typeof audioManager !== "undefined") ? audioManager.statusText : "Audio status unavailable"
                            color: "#0f172a"; font.pixelSize: 11; font.weight: Font.DemiBold
                        }
                        Text {
                            visible: typeof audioManager !== "undefined" && audioManager.errorMessage.length > 0
                            width: parent.width; wrapMode: Text.WordWrap
                            text: (typeof audioManager !== "undefined") ? audioManager.errorMessage : ""
                            color: "#991b1b"; font.pixelSize: 11
                        }
                        Row {
                            spacing: 6
                            Rectangle {
                                width: 92; height: 24; radius: 12; color: "#007aff"
                                Text { anchors.centerIn: parent; text: "Test Sound"; color: "#ffffff"; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (typeof audioManager !== "undefined") audioManager.playTestSound() }
                            }
                            Rectangle {
                                width: 100; height: 24; radius: 12; color: "#1C0f172a"
                                Text { anchors.centerIn: parent; text: "Restart Audio"; color: "#0f172a"; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (typeof audioManager !== "undefined") audioManager.restartAudioServices() }
                            }
                        }
                    }
                }

                Text { text: "Audio Outputs"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold }
                Text { visible: (typeof audioManager !== "undefined" ? audioManager.outputs : controlCenter.audioOutputs).length === 0; text: "No audio output devices found."; color: "#475569"; font.pixelSize: 11 }
                Repeater {
                    model: (typeof audioManager !== "undefined") ? audioManager.outputs : controlCenter.audioOutputs
                    Rectangle {
                        width: parent.width; height: 36; radius: 10
                        color: "#D4EDF5FE"; border.width: 1; border.color: modelData.active ? "#007aff" : "#A6FFFFFF"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
                            text: (modelData.active ? "✓  " : "") + (modelData.description ? modelData.description : modelData.name)
                            color: "#0f172a"; font.pixelSize: 11; elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (typeof audioManager !== "undefined") audioManager.selectOutput(modelData.name)
                                else controlCenter.selectAudioOutput(modelData.name)
                            }
                        }
                    }
                }

                Text { text: "Application Volume"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold; topPadding: 4 }
                Text { visible: (typeof audioManager === "undefined") || audioManager.streams.length === 0; text: "No active application audio streams."; color: "#475569"; font.pixelSize: 11 }
                Repeater {
                    model: (typeof audioManager !== "undefined") ? audioManager.streams : []
                    Rectangle {
                        width: parent.width; height: 56; radius: 10
                        color: "#D4EDF5FE"; border.width: 1; border.color: "#A6FFFFFF"
                        Column {
                            anchors.fill: parent; anchors.margins: 8; spacing: 2
                            Row {
                                width: parent.width
                                Text {
                                    width: parent.width - 52; elide: Text.ElideRight
                                    text: modelData.appName + (modelData.muted ? " (Muted)" : " • " + modelData.volume + "%")
                                    color: "#0f172a"; font.pixelSize: 11; font.weight: Font.Medium
                                }
                                Text {
                                    width: 52; horizontalAlignment: Text.AlignRight
                                    text: modelData.muted ? "Unmute" : "Mute"
                                    color: "#007aff"; font.pixelSize: 11
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: audioManager.setStreamMuted(modelData.id, !modelData.muted)
                                    }
                                }
                            }
                            Slider {
                                width: parent.width; height: 20
                                from: 0; to: 100; stepSize: 1
                                value: modelData.volume
                                onMoved: audioManager.setStreamVolume(modelData.id, Math.round(value))
                            }
                        }
                    }
                }

                Text { text: "Audio Inputs"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold; topPadding: 4 }
                Text { visible: (typeof audioManager !== "undefined" ? audioManager.inputs : controlCenter.audioInputs).length === 0; text: "No audio input devices found."; color: "#475569"; font.pixelSize: 11 }
                Repeater {
                    model: (typeof audioManager !== "undefined") ? audioManager.inputs : controlCenter.audioInputs
                    Rectangle {
                        width: parent.width; height: 36; radius: 10
                        color: "#D4EDF5FE"; border.width: 1; border.color: modelData.active ? "#007aff" : "#A6FFFFFF"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
                            text: (modelData.active ? "✓  " : "") + modelData.name
                            color: "#0f172a"; font.pixelSize: 11; elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (typeof audioManager !== "undefined") audioManager.selectInput(modelData.name)
                                else controlCenter.selectAudioInput(modelData.name)
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width; height: 32; radius: 10; color: "#1C0f172a"
                    Text { anchors.centerIn: parent; text: "Open Sound Settings"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { panelRoot.closeRequested(); controlCenter.requestOpenSettings("sound") }
                    }
                }
            }

            // ==================== BATTERY & POWER SUB-VIEW ====================
            Column {
                visible: panelRoot.activeSubView === "battery"
                width: parent.width
                spacing: 8

                Rectangle {
                    width: parent.width; height: batDetCol.implicitHeight + 20; radius: 14
                    color: "#D4EDF5FE"; border.width: 1; border.color: "#A6FFFFFF"
                    Column {
                        id: batDetCol
                        anchors.fill: parent; anchors.margins: 10; spacing: 4
                        Text {
                            text: batteryMonitor.available
                                  ? ("Battery: " + batteryMonitor.percentage + "% (" + batteryMonitor.status + ")")
                                  : "AC Power (No battery detected)"
                            color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold
                        }
                        Text {
                            visible: batteryMonitor.available && batteryMonitor.powerDrawText.length > 0
                            text: "Power Draw: " + batteryMonitor.powerDrawText + " • Health: " + batteryMonitor.healthSummary
                            color: "#475569"; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width
                        }
                    }
                }

                Text { text: "Power Mode"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold }
                Row {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: [
                            { id: "power-saver", label: "Saver" },
                            { id: "balanced", label: "Balanced" },
                            { id: "performance", label: "Perf" }
                        ]
                        Rectangle {
                            width: (parent.width - 12) / 3; height: 30; radius: 10
                            color: controlCenter.powerMode === modelData.id ? "#007aff" : "#D4EDF5FE"
                            border.width: 1; border.color: "#A6FFFFFF"
                            opacity: controlCenter.powerModeAvailable ? 1.0 : 0.6
                            Text {
                                anchors.centerIn: parent; text: modelData.label
                                color: controlCenter.powerMode === modelData.id ? "#ffffff" : "#0f172a"
                                font.pixelSize: 11; font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: controlCenter.setPowerMode(modelData.id)
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width; height: 32; radius: 10; color: "#1C0f172a"
                    Text { anchors.centerIn: parent; text: "Open Battery Settings"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.Medium }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { panelRoot.closeRequested(); controlCenter.requestOpenSettings("battery") }
                    }
                }
            }

            // ==================== EDIT QUICK ACTIONS SUB-VIEW ====================
            Column {
                visible: panelRoot.editMode
                width: parent.width
                spacing: 8

                Row {
                    width: parent.width
                    Text { text: "Pinned Quick Actions"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold; width: parent.width - 96 }
                    Rectangle {
                        width: 96; height: 22; radius: 11; color: "#1C0f172a"
                        Text { anchors.centerIn: parent; text: "Reset Defaults"; color: "#0f172a"; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.resetQuickActions() }
                    }
                }

                Repeater {
                    model: controlCenter.activeActions
                    Rectangle {
                        width: parent.width; height: 34; radius: 10
                        color: "#D4EDF5FE"; border.width: 1; border.color: "#A6FFFFFF"
                        Row {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 90
                                text: modelData.label + " (" + modelData.category + ")"
                                color: "#0f172a"; font.pixelSize: 11; elide: Text.ElideRight
                            }
                            Rectangle {
                                width: 22; height: 22; radius: 6; color: "#1A0f172a"; anchors.verticalCenter: parent.verticalCenter
                                Text { anchors.centerIn: parent; text: "↑"; color: "#0f172a"; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.moveQuickAction(index, index - 1) }
                            }
                            Rectangle {
                                width: 22; height: 22; radius: 6; color: "#1A0f172a"; anchors.verticalCenter: parent.verticalCenter
                                Text { anchors.centerIn: parent; text: "↓"; color: "#0f172a"; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.moveQuickAction(index, index + 1) }
                            }
                            Rectangle {
                                width: 22; height: 22; radius: 6; color: "#33DC2626"; anchors.verticalCenter: parent.verticalCenter
                                Text { anchors.centerIn: parent; text: "✕"; color: "#991B1B"; font.pixelSize: 10 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.removeQuickAction(modelData.id) }
                            }
                        }
                    }
                }

                Text { text: "Available Actions (Tap to Add)"; color: "#0f172a"; font.pixelSize: 12; font.weight: Font.DemiBold; topPadding: 6 }
                Repeater {
                    model: controlCenter.quickActionsCatalog
                    Rectangle {
                        visible: controlCenter.activeActionIds.indexOf(modelData.id) === -1
                        width: parent.width; height: 32; radius: 10
                        color: "#BFE0EEFC"; border.width: 1; border.color: "#A6FFFFFF"
                        Row {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 44
                                text: modelData.label + " • " + modelData.category
                                color: "#0f172a"; font.pixelSize: 11; elide: Text.ElideRight
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+ Add"
                                color: "#007aff"; font.pixelSize: 11; font.weight: Font.DemiBold
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: controlCenter.addQuickAction(modelData.id)
                        }
                    }
                }
            }
        }
    }
}
