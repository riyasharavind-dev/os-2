import QtQuick

/**
 * @brief Always-visible top-center pure-black rounded-rectangle Dynamic Island.
 * Morphs into a rounded square during Lock Screen Face Unlock scanning.
 */
Rectangle {
    id: islandRoot

    property real maxWidth: 480
    property bool lockedMode: false
    property bool hideSensitive: false
    property bool showPreviews: true
    property bool chargingAnimActive: false

    readonly property string bioState: typeof biometricAuth !== "undefined" ? biometricAuth.state : "idle"
    readonly property bool bioActive: lockedMode &&
                                      bioState !== "idle" &&
                                      bioState !== "password_fallback"
    readonly property bool bioScanning: bioState === "initializing_camera" ||
                                        bioState === "waiting_for_face" ||
                                        bioState === "face_detected" ||
                                        bioState === "scanning" ||
                                        bioState === "verifying_liveness" ||
                                        bioState === "matching"
    readonly property bool active: !bioActive &&
                                   notificationManager.hasNotification &&
                                   (!lockedMode || showPreviews)

    height: bioActive ? 104 : (active ? Math.max(44, notifRow.implicitHeight + 16) : 30)
    width: bioActive
           ? (bioState === "camera_unavailable" || bioState === "auth_failed" ? 210 : 104)
           : (active
              ? Math.min(maxWidth, Math.max(250, notifRow.implicitWidth + 32))
              : 136)
    radius: bioActive ? 26 : (active ? 18 : 11)

    color: "#000000"
    border.width: 0

    Timer {
        id: chargingDisplayTimer
        interval: 3500
        repeat: false
        onTriggered: islandRoot.chargingAnimActive = false
    }

    Connections {
        target: typeof batteryMonitor !== "undefined" ? batteryMonitor : null
        function onChargingStarted() {
            if (!islandRoot.chargingAnimActive) {
                islandRoot.chargingAnimActive = true
                chargingDisplayTimer.restart()
            }
        }
        function onChargingStopped() {
            chargingDisplayTimer.stop()
            islandRoot.chargingAnimActive = false
        }
    }

    Behavior on width {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on height {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on radius {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    // Charging Animation inside existing 136x30 Island boundaries (no resize)
    Item {
        id: chargingOverlay
        anchors.fill: parent
        visible: islandRoot.chargingAnimActive && !islandRoot.bioActive && !islandRoot.active
        opacity: visible ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 11
            anchors.verticalCenter: parent.verticalCenter
            text: "Charging"
            color: "#f8fafc"
            font.pixelSize: 11
            font.weight: Font.Medium
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (typeof batteryMonitor !== "undefined" && batteryMonitor.available)
                      ? (batteryMonitor.percentage + "%")
                      : ""
                color: "#f8fafc"
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }

            Canvas {
                id: boltCanvas
                width: 10
                height: 14
                anchors.verticalCenter: parent.verticalCenter
                antialiasing: true

                property real pulseScale: 1.0
                SequentialAnimation on pulseScale {
                    running: chargingOverlay.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.18; duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                }
                scale: pulseScale

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    ctx.fillStyle = "#10b981"
                    ctx.beginPath()
                    ctx.moveTo(6.2, 0.5)
                    ctx.lineTo(1.2, 7.8)
                    ctx.lineTo(4.8, 7.8)
                    ctx.lineTo(3.6, 13.5)
                    ctx.lineTo(8.8, 6.0)
                    ctx.lineTo(5.2, 6.0)
                    ctx.closePath()
                    ctx.fill()
                }
            }
        }
    }

    // Face Unlock Scanning / Result State (pure black rounded square)
    Item {
        anchors.fill: parent
        visible: islandRoot.bioActive

        // Camera Activity Indicator (green dot when camera is actively capturing)
        Rectangle {
            visible: typeof biometricAuth !== "undefined" && biometricAuth.cameraActive
            width: 7
            height: 7
            radius: 3.5
            color: "#22c55e"
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 10
            anchors.rightMargin: 10
        }

        Column {
            anchors.centerIn: parent
            spacing: 6

            // Minimal Face Frame / Status Glyph
            Item {
                width: 46
                height: 46
                anchors.horizontalCenter: parent.horizontalCenter

                property real pulseScale: 1.0
                SequentialAnimation on pulseScale {
                    running: islandRoot.bioScanning
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.08; duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                }

                Canvas {
                    id: faceGlyph
                    anchors.fill: parent
                    scale: parent.pulseScale
                    antialiasing: true

                    property string currentBioState: islandRoot.bioState
                    onCurrentBioStateChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var st = currentBioState
                        var stroke = "#f8fafc"
                        if (st === "auth_success") stroke = "#22c55e"
                        else if (st === "auth_failed" || st === "camera_unavailable") stroke = "#f87171"
                        else if (st === "face_detected" || st === "verifying_liveness" || st === "matching") stroke = "#38bdf8"

                        ctx.strokeStyle = stroke
                        ctx.lineWidth = 2.2
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"

                        // Corner brackets
                        var b = 10
                        var m = 5
                        var e = 41
                        ctx.beginPath()
                        ctx.moveTo(m, m + b); ctx.lineTo(m, m); ctx.lineTo(m + b, m)
                        ctx.moveTo(e - b, m); ctx.lineTo(e, m); ctx.lineTo(e, m + b)
                        ctx.moveTo(m, e - b); ctx.lineTo(m, e); ctx.lineTo(m + b, e)
                        ctx.moveTo(e - b, e); ctx.lineTo(e, e); ctx.lineTo(e, e - b)
                        ctx.stroke()

                        if (st === "auth_success") {
                            ctx.beginPath()
                            ctx.moveTo(15, 24); ctx.lineTo(21, 30); ctx.lineTo(32, 17)
                            ctx.stroke()
                        } else if (st === "camera_unavailable" || st === "auth_failed") {
                            ctx.beginPath()
                            ctx.moveTo(17, 17); ctx.lineTo(29, 29)
                            ctx.moveTo(29, 17); ctx.lineTo(17, 29)
                            ctx.stroke()
                        } else {
                            // Minimal face eyes & smile
                            ctx.beginPath()
                            ctx.moveTo(17, 18); ctx.lineTo(17, 21)
                            ctx.moveTo(29, 18); ctx.lineTo(29, 21)
                            ctx.moveTo(23, 20); ctx.lineTo(23, 25); ctx.lineTo(21, 26)
                            ctx.arc(23, 26, 5.5, 0.2 * Math.PI, 0.8 * Math.PI, false)
                            ctx.stroke()
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    switch (islandRoot.bioState) {
                    case "initializing_camera": return "Starting Camera"
                    case "camera_unavailable":  return "Camera Unavailable"
                    case "waiting_for_face":    return "Look at Camera"
                    case "face_detected":       return "Face Detected"
                    case "scanning":            return "Scanning..."
                    case "verifying_liveness":  return "Verifying..."
                    case "matching":            return "Matching..."
                    case "auth_success":        return "Unlocked"
                    case "auth_failed":         return "Not Recognized"
                    default:                    return ""
                    }
                }
                color: islandRoot.bioState === "auth_success"
                       ? "#4ade80"
                       : (islandRoot.bioState === "camera_unavailable" || islandRoot.bioState === "auth_failed"
                          ? "#fca5a5"
                          : "#e2e8f0")
                font.pixelSize: 11
                font.weight: Font.Medium
            }
        }
    }

    // Active notification preview (idle state has zero text or decorations)
    Row {
        id: notifRow
        anchors.centerIn: parent
        width: Math.min(islandRoot.maxWidth - 32, implicitWidth)
        spacing: 10
        visible: islandRoot.active

        Rectangle {
            width: 8
            height: 8
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            color: "#38bdf8"
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(islandRoot.maxWidth - 52, Math.max(titleRow.implicitWidth, msgText.implicitWidth))
            spacing: 1

            Row {
                id: titleRow
                spacing: 6

                Text {
                    visible: notificationManager.source.length > 0
                    text: notificationManager.source
                    color: "#93c5fd"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: notificationManager.source.length > 0
                    text: "•"
                    color: "#64748b"
                    font.pixelSize: 11
                }

                Text {
                    text: (islandRoot.lockedMode && islandRoot.hideSensitive)
                          ? "Notification"
                          : notificationManager.title
                    color: "#f8fafc"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            Text {
                id: msgText
                readonly property string displayMsg: (islandRoot.lockedMode && islandRoot.hideSensitive)
                                                   ? "Content hidden while locked"
                                                   : notificationManager.message
                visible: displayMsg.length > 0
                width: Math.min(islandRoot.maxWidth - 52, implicitWidth)
                text: displayMsg
                color: "#cbd5e1"
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: islandRoot.active && !islandRoot.lockedMode
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (islandRoot.active && !islandRoot.lockedMode) {
                notificationManager.openNotification(notificationManager.activeId)
            }
        }
    }
}
