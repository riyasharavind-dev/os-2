import QtQuick
import QtQuick.Controls

/**
 * @brief Redesigned translucent dark-glass Control Center (Reference Image 1)
 *        with an integrated Expanded Wi-Fi Panel (Reference Image 2) backed by
 *        the shared asynchronous WifiService.
 */
Rectangle {
    id: panelRoot

    property bool open: false
    property string activeSubView: ""
    property bool editMode: false
    property string pendingSsid: ""
    property bool pendingSecured: false
    property string pendingPassword: ""
    property bool confirmOpenNetwork: false

    signal closeRequested()

    function openSubView(name) {
        activeSubView = name || ""
        editMode = false
        pendingSsid = ""
        pendingPassword = ""
        confirmOpenNetwork = false
        if (activeSubView === "wifi") {
            wifiService.refresh()
        } else if (activeSubView === "bluetooth") {
            controlCenter.refreshBluetoothDevices()
        }
    }

    width: 368
    radius: 24
    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.topMargin: 54
    anchors.bottomMargin: 58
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
            wifiService.refresh()
        } else {
            activeSubView = ""
            editMode = false
            pendingSsid = ""
            pendingPassword = ""
            confirmOpenNetwork = false
        }
    }

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#E623232A" }
        GradientStop { position: 1.0; color: "#D917171C" }
    }

    border.width: 1
    border.color: "#33FFFFFF"

    // Absorb background clicks inside panel
    MouseArea {
        anchors.fill: parent
        onPressed: function(mouse) { mouse.accepted = true }
    }

    // Helper for tile metadata & availability
    function tileInfo(id) {
        if (id === "bluetooth") {
            return {
                title: "Bluetooth",
                icon: "ᛒ",
                active: controlCenter.bluetoothEnabled,
                available: controlCenter.bluetoothAvailable,
                expandable: true
            }
        }
        if (id === "darkmode") {
            return {
                title: "Dark mode",
                icon: "◐",
                active: controlCenter.darkMode,
                available: true,
                expandable: false
            }
        }
        if (id === "nightlight") {
            return {
                title: "Night Light",
                icon: "👁",
                active: controlCenter.nightLight,
                available: controlCenter.nightLightAvailable,
                expandable: false
            }
        }
        if (id === "batterysaver") {
            return {
                title: "Battery Saver",
                icon: "🔋",
                active: controlCenter.batterySaver,
                available: true,
                expandable: true
            }
        }
        if (id === "powermode") {
            return {
                title: "Power Mode",
                icon: "⚡",
                active: controlCenter.powerMode === "performance",
                available: controlCenter.powerModeAvailable,
                expandable: true
            }
        }
        if (id === "autorotate") {
            return {
                title: "Auto-rotate",
                icon: "↻",
                active: controlCenter.autoRotate,
                available: controlCenter.autoRotateAvailable,
                expandable: false
            }
        }
        if (id === "location") {
            return {
                title: "Location",
                icon: "📍",
                active: false,
                available: controlCenter.locationAvailable,
                expandable: false
            }
        }
        if (id === "hotspot") {
            return {
                title: "Hotspot",
                icon: "📡",
                active: controlCenter.hotspotActive,
                available: controlCenter.hotspotAvailable,
                expandable: false
            }
        }
        if (id === "screenshot") {
            return {
                title: "Screenshot",
                icon: "📷",
                active: false,
                available: true,
                expandable: false
            }
        }
        if (id === "recording") {
            return {
                title: "Record",
                icon: "⏺",
                active: controlCenter.recording,
                available: controlCenter.recordingAvailable,
                expandable: false
            }
        }
        if (id === "lock") {
            return {
                title: "Lock",
                icon: "🔒",
                active: false,
                available: true,
                expandable: false
            }
        }
        return {
            title: "Settings",
            icon: "⚙",
            active: false,
            available: true,
            expandable: false
        }
    }

    function triggerTile(id) {
        if (id === "bluetooth") {
            openSubView("bluetooth")
        } else if (id === "darkmode") {
            controlCenter.setDarkMode(!controlCenter.darkMode)
        } else if (id === "nightlight") {
            controlCenter.setNightLight(!controlCenter.nightLight)
        } else if (id === "batterysaver") {
            controlCenter.setBatterySaver(!controlCenter.batterySaver)
        } else if (id === "powermode") {
            openSubView("battery")
        } else if (id === "autorotate") {
            controlCenter.setAutoRotate(!controlCenter.autoRotate)
        } else if (id === "hotspot") {
            controlCenter.toggleHotspot()
        } else if (id === "screenshot") {
            panelRoot.closeRequested()
            controlCenter.captureScreenshot()
        } else if (id === "recording") {
            controlCenter.toggleScreenRecording()
        } else if (id === "lock") {
            panelRoot.closeRequested()
            controlCenter.lockScreen()
        } else if (id === "settings") {
            panelRoot.closeRequested()
            controlCenter.openSettingsSection("system")
        }
    }

    readonly property var gridTileIds: [
        "bluetooth", "darkmode", "nightlight", "batterysaver",
        "powermode", "autorotate", "location", "hotspot",
        "screenshot", "recording", "lock", "settings"
    ]

    // =========================================================================
    // MAIN CONTROL CENTER VIEW (Reference Image 1)
    // =========================================================================
    Flickable {
        id: mainFlick
        visible: panelRoot.activeSubView.length === 0
        anchors.fill: parent
        anchors.margins: 16
        contentHeight: mainCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: mainCol
            width: mainFlick.width
            spacing: 12

            // Top Action & Status Bar
            Row {
                width: parent.width
                height: 34

                Rectangle {
                    height: 28
                    width: statusBadgeRow.implicitWidth + 18
                    radius: 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: wifiService.connected ? "#22C55E" : "#38FFFFFF"

                    Row {
                        id: statusBadgeRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: wifiService.connected ? "●" : "○"
                            color: "#FFFFFF"
                            font.pixelSize: 10
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: wifiService.connected
                                  ? wifiService.connectedSsid
                                  : (controlCenter.ethernetConnected ? "Ethernet" : "Controls")
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }
                }

                Item {
                    width: Math.max(8, parent.width - 118 - statusBadgeRow.implicitWidth - 18)
                    height: 1
                }

                Row {
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter

                    // Settings gear button
                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: gearArea.containsMouse ? "#3DFFFFFF" : "#24FFFFFF"
                        Text { anchors.centerIn: parent; text: "⚙"; color: "#FFFFFF"; font.pixelSize: 15 }
                        MouseArea {
                            id: gearArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                panelRoot.closeRequested()
                                controlCenter.openSettingsSection("wifi")
                            }
                        }
                    }

                    // Edit Quick Actions button
                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: panelRoot.editMode ? "#0078D4" : (editArea.containsMouse ? "#3DFFFFFF" : "#24FFFFFF")
                        Text { anchors.centerIn: parent; text: "✎"; color: "#FFFFFF"; font.pixelSize: 14 }
                        MouseArea {
                            id: editArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.editMode = !panelRoot.editMode
                        }
                    }

                    // Refresh button
                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: moreArea.containsMouse ? "#3DFFFFFF" : "#24FFFFFF"
                        Text { anchors.centerIn: parent; text: "⋮"; color: "#FFFFFF"; font.pixelSize: 16; font.bold: true }
                        MouseArea {
                            id: moreArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                controlCenter.refresh()
                                wifiService.refresh()
                            }
                        }
                    }
                }
            }

            // Feedback Banner (errors / unavailable notices)
            Rectangle {
                visible: controlCenter.lastFeedback.length > 0 || wifiService.errorMessage.length > 0
                width: parent.width
                height: feedbackText.implicitHeight + 14
                radius: 12
                color: "#33EF4444"
                border.width: 1
                border.color: "#66F87171"

                Text {
                    id: feedbackText
                    anchors.fill: parent
                    anchors.margins: 7
                    wrapMode: Text.WordWrap
                    text: wifiService.errorMessage.length > 0 ? wifiService.errorMessage : controlCenter.lastFeedback
                    color: "#FECACA"
                    font.pixelSize: 11
                }
            }

            // BENTO ROW 1: Connectivity Card (left) + Media Card (right)
            Row {
                width: parent.width
                spacing: 12

                // Left Connectivity Card
                Rectangle {
                    width: (parent.width - 12) / 2
                    height: 132
                    radius: 20
                    color: "#22FFFFFF"
                    border.width: 1
                    border.color: "#20FFFFFF"

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Top Wi-Fi Row (button + SSID/status + expand)
                        Row {
                            width: parent.width
                            height: 46
                            spacing: 10

                            Rectangle {
                                width: 42; height: 42; radius: 21
                                anchors.verticalCenter: parent.verticalCenter
                                color: wifiService.connected
                                       ? "#2563EB"
                                       : (wifiService.enabled ? "#3B82F6" : "#33FFFFFF")
                                Text {
                                    anchors.centerIn: parent
                                    text: "🛜"
                                    color: "#FFFFFF"
                                    font.pixelSize: 16
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (wifiService.hardwareAvailable && wifiService.serviceAvailable) {
                                            wifiService.setWifiEnabled(!wifiService.enabled)
                                        } else {
                                            panelRoot.openSubView("wifi")
                                        }
                                    }
                                }
                            }

                            Column {
                                width: parent.width - 52
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: wifiService.connected ? wifiService.connectedSsid : "Wi-Fi"
                                    color: "#FFFFFF"
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: !wifiService.serviceAvailable
                                          ? "NM Offline"
                                          : (!wifiService.hardwareAvailable
                                             ? "Unavailable"
                                             : (wifiService.connected ? "Connected" : (wifiService.enabled ? "On ›" : "Off ›")))
                                    color: "#B8FFFFFF"
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panelRoot.openSubView("wifi")
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#1FFFFFFF"
                        }

                        // Bottom Row: Ethernet + Airplane Mode
                        Row {
                            width: parent.width
                            height: 42
                            spacing: 12

                            Rectangle {
                                width: 42; height: 42; radius: 21
                                color: controlCenter.ethernetConnected ? "#22C55E" : "#2EFFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: "⇅"
                                    color: "#FFFFFF"
                                    font.pixelSize: 16
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panelRoot.openSubView("wifi")
                                }
                            }

                            Rectangle {
                                width: 42; height: 42; radius: 21
                                color: controlCenter.airplaneMode ? "#F59E0B" : "#2EFFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: "✈"
                                    color: "#FFFFFF"
                                    font.pixelSize: 16
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlCenter.setAirplaneMode(!controlCenter.airplaneMode)
                                }
                            }
                        }
                    }
                }

                // Right Media Card
                Rectangle {
                    width: (parent.width - 12) / 2
                    height: 132
                    radius: 20
                    color: "#22FFFFFF"
                    border.width: 1
                    border.color: "#20FFFFFF"

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Row {
                            width: parent.width
                            height: 40
                            Rectangle {
                                width: 38; height: 38; radius: 10
                                color: "#D9FFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: "♪"
                                    color: "#475569"
                                    font.pixelSize: 18
                                    font.bold: true
                                }
                            }
                            Item { width: parent.width - 66; height: 1 }
                            Rectangle {
                                width: 28; height: 28; radius: 14
                                color: "#22FFFFFF"
                                Text { anchors.centerIn: parent; text: "🔊"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panelRoot.openSubView("audio")
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: controlCenter.mediaAvailable && controlCenter.mediaTitle.length > 0
                                  ? controlCenter.mediaTitle
                                  : "Not playing"
                            color: "#FFFFFF"
                            font.pixelSize: 13
                            font.bold: true
                        }

                        Row {
                            width: parent.width
                            height: 30
                            spacing: 14
                            anchors.horizontalCenter: parent.horizontalCenter

                            Rectangle {
                                width: 32; height: 28; radius: 8
                                color: "transparent"
                                Text { anchors.centerIn: parent; text: "⏮"; color: controlCenter.mediaAvailable ? "#FFFFFF" : "#66FFFFFF"; font.pixelSize: 15 }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: controlCenter.mediaAvailable
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlCenter.mediaPrevious()
                                }
                            }
                            Rectangle {
                                width: 36; height: 28; radius: 8
                                color: "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: controlCenter.mediaPlaying ? "⏸" : "▶"
                                    color: controlCenter.mediaAvailable ? "#FFFFFF" : "#88FFFFFF"
                                    font.pixelSize: 16
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: controlCenter.mediaAvailable
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlCenter.mediaPlayPause()
                                }
                            }
                            Rectangle {
                                width: 32; height: 28; radius: 8
                                color: "transparent"
                                Text { anchors.centerIn: parent; text: "⏭"; color: controlCenter.mediaAvailable ? "#FFFFFF" : "#66FFFFFF"; font.pixelSize: 15 }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: controlCenter.mediaAvailable
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlCenter.mediaNext()
                                }
                            }
                        }
                    }
                }
            }

            // BENTO ROW 2: Stacked Audio/DND Pills (left) + Vertical Sliders (right)
            Row {
                width: parent.width
                spacing: 12

                // Left Stacked Pills
                Column {
                    width: (parent.width - 12) / 2
                    spacing: 10

                    // Audio / Mic Mute Split Pill
                    Rectangle {
                        width: parent.width
                        height: 54
                        radius: 18
                        color: "#22FFFFFF"
                        border.width: 1
                        border.color: "#20FFFFFF"

                        Row {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Rectangle {
                                width: (parent.width - 17) / 2
                                height: parent.height
                                radius: 14
                                color: controlCenter.muted ? "#EF4444" : "#26FFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: controlCenter.muted ? "🔇" : "🔊"
                                    color: "#FFFFFF"
                                    font.pixelSize: 16
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlCenter.setMuted(!controlCenter.muted)
                                }
                            }

                            Rectangle {
                                width: 1
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#26FFFFFF"
                            }

                            Rectangle {
                                width: (parent.width - 17) / 2
                                height: parent.height
                                radius: 14
                                color: controlCenter.micMuted ? "#F59E0B" : "#26FFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: controlCenter.micMuted ? "🎙✕" : "🎙"
                                    color: "#FFFFFF"
                                    font.pixelSize: 14
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: controlCenter.micAvailable
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controlCenter.setMicMuted(!controlCenter.micMuted)
                                }
                            }
                        }
                    }

                    // Do Not Disturb Pill
                    Rectangle {
                        width: parent.width
                        height: 54
                        radius: 18
                        color: controlCenter.doNotDisturb ? "#4F46E5" : "#22FFFFFF"
                        border.width: 1
                        border.color: controlCenter.doNotDisturb ? "#818CF8" : "#20FFFFFF"

                        Row {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 10

                            Rectangle {
                                width: 38; height: 38; radius: 19
                                anchors.verticalCenter: parent.verticalCenter
                                color: controlCenter.doNotDisturb ? "#FFFFFF" : "#2EFFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: "🌙"
                                    color: controlCenter.doNotDisturb ? "#4F46E5" : "#FFFFFF"
                                    font.pixelSize: 15
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 48
                                wrapMode: Text.WordWrap
                                text: "Do Not\nDisturb"
                                color: "#FFFFFF"
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlCenter.setDoNotDisturb(!controlCenter.doNotDisturb)
                        }
                    }
                }

                // Right Tall Vertical Pill Sliders (Volume + Brightness)
                Row {
                    width: (parent.width - 12) / 2
                    spacing: 12

                    // Vertical Volume Slider
                    Rectangle {
                        id: volTrack
                        width: (parent.width - 12) / 2
                        height: 118
                        radius: 20
                        color: "#22FFFFFF"
                        border.width: 1
                        border.color: "#26FFFFFF"
                        clip: true

                        readonly property real ratio: controlCenter.audioAvailable
                                                      ? Math.max(0.0, Math.min(1.0, controlCenter.volume / 100.0))
                                                      : 0.0

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Math.round(parent.height * parent.ratio)
                            color: "#EBFFFFFF"
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            text: controlCenter.muted ? "🔇" : "🔊"
                            color: volTrack.ratio > 0.25 ? "#2563EB" : "#FFFFFF"
                            font.pixelSize: 18
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: controlCenter.audioAvailable
                            cursorShape: Qt.PointingHandCursor
                            function applyY(yPos) {
                                var pct = Math.round((1.0 - Math.max(0.0, Math.min(1.0, yPos / volTrack.height))) * 100)
                                controlCenter.setVolume(pct)
                            }
                            onPressed: function(mouse) { applyY(mouse.y) }
                            onPositionChanged: function(mouse) { if (pressed) applyY(mouse.y) }
                            onWheel: function(wheel) {
                                var delta = wheel.angleDelta.y > 0 ? 5 : -5
                                controlCenter.setVolume(Math.max(0, Math.min(100, controlCenter.volume + delta)))
                            }
                        }
                    }

                    // Vertical Brightness Slider
                    Rectangle {
                        id: brightTrack
                        width: (parent.width - 12) / 2
                        height: 118
                        radius: 20
                        color: "#22FFFFFF"
                        border.width: 1
                        border.color: "#26FFFFFF"
                        opacity: controlCenter.brightnessAvailable ? 1.0 : 0.45
                        clip: true

                        readonly property real ratio: controlCenter.brightnessAvailable
                                                      ? Math.max(0.0, Math.min(1.0, controlCenter.brightness / 100.0))
                                                      : 0.0

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Math.round(parent.height * parent.ratio)
                            color: "#EBFFFFFF"
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            text: controlCenter.brightnessAvailable ? "☀" : "N/A"
                            color: brightTrack.ratio > 0.25 ? "#0F172A" : "#FFFFFF"
                            font.pixelSize: controlCenter.brightnessAvailable ? 18 : 11
                            font.bold: !controlCenter.brightnessAvailable
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: controlCenter.brightnessAvailable
                            cursorShape: controlCenter.brightnessAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                            function applyY(yPos) {
                                var pct = Math.round((1.0 - Math.max(0.0, Math.min(1.0, yPos / brightTrack.height))) * 100)
                                controlCenter.setBrightness(pct)
                            }
                            onPressed: function(mouse) { applyY(mouse.y) }
                            onPositionChanged: function(mouse) { if (pressed) applyY(mouse.y) }
                        }
                    }
                }
            }

            // QUICK SETTINGS 4-COLUMN GRID (Reference Image 1)
            Grid {
                width: parent.width
                columns: 4
                columnSpacing: 10
                rowSpacing: 12

                Repeater {
                    model: panelRoot.gridTileIds
                    delegate: Column {
                        width: (mainCol.width - 30) / 4
                        spacing: 5
                        readonly property var info: panelRoot.tileInfo(modelData)

                        Rectangle {
                            width: 56
                            height: 56
                            radius: 16
                            anchors.horizontalCenter: parent.horizontalCenter
                            opacity: info.available ? 1.0 : 0.42
                            color: info.active ? "#F2FFFFFF" : (tileMouse.containsMouse ? "#36FFFFFF" : "#22FFFFFF")
                            border.width: 1
                            border.color: info.active ? "#FFFFFF" : "#24FFFFFF"

                            Text {
                                anchors.centerIn: parent
                                text: info.icon
                                color: info.active ? "#2563EB" : "#FFFFFF"
                                font.pixelSize: 20
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: info.available
                                cursorShape: info.available ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: panelRoot.triggerTile(modelData)
                            }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: info.available ? info.title : (info.title + " (N/A)")
                            color: info.available ? "#E6FFFFFF" : "#88FFFFFF"
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // EXPANDED WI-FI PANEL (Reference Image 2)
    // =========================================================================
    Item {
        id: wifiPanel
        visible: panelRoot.activeSubView === "wifi"
        anchors.fill: parent

        Column {
            anchors.fill: parent

            // Centered Header with Back & Toggle
            Item {
                width: parent.width
                height: 62

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 30; radius: 15
                    color: wifiBackArea.containsMouse ? "#33FFFFFF" : "#1FFFFFFF"
                    Text { anchors.centerIn: parent; text: "‹"; color: "#FFFFFF"; font.pixelSize: 18; font.bold: true }
                    MouseArea {
                        id: wifiBackArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panelRoot.openSubView("")
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "🛜"
                        color: "#FFFFFF"
                        font.pixelSize: 20
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wi-Fi"
                        color: "#FFFFFF"
                        font.pixelSize: 16
                        font.bold: true
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 52; height: 26; radius: 13
                    color: wifiService.hardwareAvailable
                           ? (wifiService.enabled ? "#2563EB" : "#33FFFFFF")
                           : "#22FFFFFF"
                    Text {
                        anchors.centerIn: parent
                        text: !wifiService.hardwareAvailable ? "N/A" : (wifiService.enabled ? "On" : "Off")
                        color: "#FFFFFF"
                        font.pixelSize: 11
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: wifiService.hardwareAvailable && wifiService.serviceAvailable
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wifiService.setWifiEnabled(!wifiService.enabled)
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#1FFFFFFF" }

            // Nearby Networks Section
            Item {
                width: parent.width
                height: parent.height - 122

                Column {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12

                    Row {
                        width: parent.width
                        height: 24
                        Text {
                            width: parent.width - 28
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Nearby networks"
                            color: "#B8FFFFFF"
                            font.pixelSize: 13
                        }
                        Rectangle {
                            width: 24; height: 24; radius: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: "transparent"
                            border.width: 2
                            border.color: wifiService.scanning ? "#60A5FA" : "#66FFFFFF"
                            Text {
                                anchors.centerIn: parent
                                text: "↻"
                                color: "#FFFFFF"
                                font.pixelSize: 12
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wifiService.scanNetworks()
                            }
                        }
                    }

                    // Error banner inside Wi-Fi panel
                    Rectangle {
                        visible: wifiService.errorMessage.length > 0
                        width: parent.width
                        height: wifiErrLbl.implicitHeight + 14
                        radius: 10
                        color: "#33EF4444"
                        border.width: 1
                        border.color: "#66F87171"
                        Text {
                            id: wifiErrLbl
                            anchors.fill: parent
                            anchors.margins: 7
                            wrapMode: Text.WordWrap
                            text: wifiService.errorMessage
                            color: "#FECACA"
                            font.pixelSize: 11
                        }
                    }

                    // Inline Password / Open-network Confirmation Box
                    Rectangle {
                        visible: panelRoot.pendingSsid.length > 0
                        width: parent.width
                        height: panelRoot.pendingSecured ? 114 : 78
                        radius: 14
                        color: "#28FFFFFF"
                        border.width: 1
                        border.color: "#44FFFFFF"

                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: panelRoot.pendingSecured
                                      ? ("Enter password for " + panelRoot.pendingSsid)
                                      : ("Connect to open network \"" + panelRoot.pendingSsid + "\"?")
                                color: "#FFFFFF"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Rectangle {
                                visible: panelRoot.pendingSecured
                                width: parent.width
                                height: 32
                                radius: 8
                                color: "#33000000"
                                border.width: 1
                                border.color: "#44FFFFFF"

                                TextInput {
                                    id: wifiPassInput
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    color: "#FFFFFF"
                                    font.pixelSize: 12
                                    echoMode: TextInput.Password
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: panelRoot.pendingPassword
                                    onTextChanged: panelRoot.pendingPassword = text
                                    Keys.onReturnPressed: {
                                        wifiService.connectToNetwork(panelRoot.pendingSsid, panelRoot.pendingPassword)
                                        panelRoot.pendingSsid = ""
                                        panelRoot.pendingPassword = ""
                                    }
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                spacing: 8
                                Rectangle {
                                    width: 68; height: 26; radius: 8
                                    color: "#22FFFFFF"
                                    Text { anchors.centerIn: parent; text: "Cancel"; color: "#FFFFFF"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            panelRoot.pendingSsid = ""
                                            panelRoot.pendingPassword = ""
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 76; height: 26; radius: 8
                                    color: "#2563EB"
                                    Text { anchors.centerIn: parent; text: "Connect"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            wifiService.connectToNetwork(panelRoot.pendingSsid, panelRoot.pendingPassword)
                                            panelRoot.pendingSsid = ""
                                            panelRoot.pendingPassword = ""
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Unavailable / Empty States
                    Text {
                        visible: !wifiService.serviceAvailable || !wifiService.hardwareAvailable || !wifiService.enabled || (wifiService.networks.length === 0 && !wifiService.scanning)
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: !wifiService.serviceAvailable
                              ? "NetworkManager service is not running."
                              : (!wifiService.hardwareAvailable
                                 ? "No Wi-Fi hardware adapter detected on this machine."
                                 : (!wifiService.enabled
                                    ? "Wi-Fi is turned off. Turn it on above to scan nearby networks."
                                    : "No nearby Wi-Fi networks found."))
                        color: "#A6FFFFFF"
                        font.pixelSize: 12
                    }

                    // Real Nearby Networks List
                    ListView {
                        width: parent.width
                        height: Math.max(60, parent.height - 44)
                        clip: true
                        spacing: 6
                        model: wifiService.networks
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 44
                            radius: 12
                            color: modelData.inUse ? "#2E2563EB" : (netRowArea.containsMouse ? "#22FFFFFF" : "transparent")
                            border.width: modelData.inUse ? 1 : 0
                            border.color: "#60A5FA"

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "🛜"
                                    color: modelData.inUse ? "#60A5FA" : "#FFFFFF"
                                    font.pixelSize: 16
                                }

                                Column {
                                    width: parent.width - 110
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: modelData.ssid
                                        color: "#FFFFFF"
                                        font.pixelSize: 13
                                        font.bold: modelData.inUse
                                    }
                                    Text {
                                        text: (modelData.inUse ? "Connected" : modelData.security) + " · " + modelData.signal + "%"
                                        color: modelData.inUse ? "#93C5FD" : "#99FFFFFF"
                                        font.pixelSize: 10
                                    }
                                }

                                Text {
                                    visible: modelData.secured && !modelData.inUse
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "🔒"
                                    color: "#B8FFFFFF"
                                    font.pixelSize: 12
                                }

                                Rectangle {
                                    visible: modelData.inUse
                                    width: 68; height: 24; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#33EF4444"
                                    Text { anchors.centerIn: parent; text: "Disconnect"; color: "#FECACA"; font.pixelSize: 10 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: wifiService.disconnectCurrent()
                                    }
                                }
                            }

                            MouseArea {
                                id: netRowArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.inUse) {
                                        return
                                    }
                                    if (modelData.saved) {
                                        wifiService.connectToNetwork(modelData.ssid, "")
                                    } else {
                                        panelRoot.pendingSsid = modelData.ssid
                                        panelRoot.pendingSecured = modelData.secured
                                        panelRoot.pendingPassword = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#1FFFFFFF" }

            // Bottom "More Wi-Fi settings" button (Reference Image 2)
            Item {
                width: parent.width
                height: 58

                Rectangle {
                    anchors.fill: parent
                    color: moreWifiArea.containsMouse ? "#18FFFFFF" : "transparent"
                    radius: 24
                    Text {
                        anchors.centerIn: parent
                        text: "More Wi-Fi settings"
                        color: "#FFFFFF"
                        font.pixelSize: 14
                        font.bold: true
                    }
                    MouseArea {
                        id: moreWifiArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            panelRoot.closeRequested()
                            controlCenter.openSettingsSection("wifi")
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SUBVIEWS: BLUETOOTH / AUDIO / BATTERY
    // =========================================================================
    Item {
        visible: panelRoot.activeSubView === "bluetooth" || panelRoot.activeSubView === "audio" || panelRoot.activeSubView === "battery"
        anchors.fill: parent

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Row {
                width: parent.width
                height: 36
                spacing: 10
                Rectangle {
                    width: 30; height: 30; radius: 15; anchors.verticalCenter: parent.verticalCenter
                    color: "#22FFFFFF"
                    Text { anchors.centerIn: parent; text: "‹"; color: "#FFFFFF"; font.pixelSize: 18; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panelRoot.openSubView("") }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: panelRoot.activeSubView === "bluetooth"
                          ? "Bluetooth"
                          : (panelRoot.activeSubView === "audio" ? "Sound Output" : "Battery & Power")
                    color: "#FFFFFF"
                    font.pixelSize: 16
                    font.bold: true
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#1FFFFFFF" }

            // Bluetooth Subview
            Column {
                visible: panelRoot.activeSubView === "bluetooth"
                width: parent.width
                spacing: 10
                Row {
                    width: parent.width
                    Text { width: parent.width - 60; text: controlCenter.bluetoothAvailable ? (controlCenter.bluetoothEnabled ? "Bluetooth is On" : "Bluetooth is Off") : "No Bluetooth adapter detected"; color: "#E6FFFFFF"; font.pixelSize: 13 }
                    Rectangle {
                        width: 54; height: 26; radius: 13
                        color: controlCenter.bluetoothEnabled ? "#2563EB" : "#33FFFFFF"
                        Text { anchors.centerIn: parent; text: controlCenter.bluetoothEnabled ? "On" : "Off"; color: "#FFFFFF"; font.pixelSize: 11 }
                        MouseArea {
                            anchors.fill: parent
                            enabled: controlCenter.bluetoothAvailable
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controlCenter.setBluetoothEnabled(!controlCenter.bluetoothEnabled)
                        }
                    }
                }
                Repeater {
                    model: controlCenter.bluetoothDevices
                    delegate: Rectangle {
                        width: parent.width; height: 40; radius: 10; color: "#1FFFFFFF"
                        Row {
                            anchors.fill: parent; anchors.margins: 10; spacing: 8
                            Text { width: parent.width - 70; elide: Text.ElideRight; text: modelData.name; color: "#FFFFFF"; font.pixelSize: 12 }
                            Text { text: modelData.connected ? "Connected" : "Paired"; color: modelData.connected ? "#60A5FA" : "#99FFFFFF"; font.pixelSize: 11 }
                        }
                    }
                }
            }

            // Audio Output Subview
            Column {
                visible: panelRoot.activeSubView === "audio"
                width: parent.width
                spacing: 8
                Repeater {
                    model: controlCenter.audioOutputs
                    delegate: Rectangle {
                        width: parent.width; height: 40; radius: 10
                        color: modelData.id === controlCenter.activeAudioOutput ? "#332563EB" : "#1FFFFFFF"
                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10; text: modelData.label; color: "#FFFFFF"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.selectAudioOutput(modelData.id) }
                    }
                }
            }

            // Battery Subview
            Column {
                visible: panelRoot.activeSubView === "battery"
                width: parent.width
                spacing: 10
                Text {
                    text: batteryMonitor.available ? ("Battery: " + batteryMonitor.percentage + "% (" + batteryMonitor.statusText + ")") : "No battery detected (AC Power)"
                    color: "#FFFFFF"
                    font.pixelSize: 13
                }
                Row {
                    spacing: 8
                    Repeater {
                        model: ["power-saver", "balanced", "performance"]
                        delegate: Rectangle {
                            width: 98; height: 32; radius: 10
                            color: controlCenter.powerMode === modelData ? "#2563EB" : "#22FFFFFF"
                            Text { anchors.centerIn: parent; text: modelData; color: "#FFFFFF"; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.setPowerMode(modelData) }
                        }
                    }
                }
            }
        }
    }
}
