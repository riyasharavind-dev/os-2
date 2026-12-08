import QtQuick

/**
 * @brief Unified edge-aligned bottom Control Panel spanning the desktop width.
 *
 * Left: Launcher button and dynamically managed running applications.
 * Right: Control Center (Wi-Fi, Controls, Circular Battery Indicator, Notifications, Date/Time).
 */
Rectangle {
    id: panelRoot

    property var runningWindows: []
    property bool launcherActive: false
    property bool hasUnreadNotifications: false

    signal launcherClicked()
    signal windowClicked(int windowId)
    signal wifiClicked()
    signal controlsClicked()
    signal batteryClicked()
    signal bellClicked()

    height: 44
    radius: 0

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: "#E6E8F6FF" }
        GradientStop { position: 0.55; color: "#E6F2F7FC" }
        GradientStop { position: 1.0; color: "#E6E0EFFC" }
    }

    // Top hairline separator
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: "#99FFFFFF"
    }

    // Left Section: Launcher + Running Applications
    Row {
        id: leftRow
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Launcher button at bottom-left corner
        Rectangle {
            id: launcherItem
            width: 32
            height: 32
            radius: 8
            anchors.verticalCenter: parent.verticalCenter
            color: panelRoot.launcherActive
                   ? "#280f172a"
                   : (launcherMouse.containsMouse ? "#1A0f172a" : "transparent")

            Grid {
                anchors.centerIn: parent
                columns: 3
                spacing: 3

                Repeater {
                    model: 9
                    Rectangle {
                        width: 3.5
                        height: 3.5
                        radius: 1
                        color: "#0f172a"
                    }
                }
            }

            MouseArea {
                id: launcherMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panelRoot.launcherClicked()
            }
        }

        // Divider between Launcher and running applications
        Rectangle {
            visible: panelRoot.runningWindows && panelRoot.runningWindows.length > 0
            width: 1
            height: 20
            anchors.verticalCenter: parent.verticalCenter
            color: "#260f172a"
        }

        // Running applications
        Repeater {
            model: panelRoot.runningWindows

            Item {
                width: 34
                height: 34
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool isFocused: Boolean(modelData.active) && !Boolean(modelData.minimized)

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: parent.isFocused
                           ? "#220f172a"
                           : (appMouse.containsMouse ? "#140f172a" : "transparent")
                }

                Image {
                    width: 22
                    height: 22
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    source: modelData.iconUrl ? modelData.iconUrl : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: modelData.iconUrl && modelData.iconUrl.length > 0
                }

                Rectangle {
                    width: 22
                    height: 22
                    radius: 6
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    color: "#2B0f172a"
                    visible: !modelData.iconUrl || modelData.iconUrl.length === 0

                    Text {
                        anchors.centerIn: parent
                        text: modelData.title ? modelData.title.charAt(0).toUpperCase() : "A"
                        color: "#0f172a"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 2
                    width: parent.isFocused ? 12 : 5
                    height: 3
                    radius: 1.5
                    color: parent.isFocused ? "#007aff" : "#64748b"
                }

                MouseArea {
                    id: appMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panelRoot.windowClicked(modelData.windowId)
                }
            }
        }
    }

    // Right Section: System Controls (Search removed)
    Row {
        id: rightRow
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "wifi"
            onClicked: panelRoot.wifiClicked()
        }

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "controls"
            onClicked: panelRoot.controlsClicked()
        }

        // Circular Battery Indicator + External Percentage (matches reference: ring + "57%")
        Row {
            id: batteryWidget
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Rectangle {
                width: batteryRowInner.implicitWidth + 10
                height: 28
                radius: 7
                color: batMouse.containsMouse ? "#1A0f172a" : "transparent"

                Row {
                    id: batteryRowInner
                    anchors.centerIn: parent
                    spacing: 6

                    Canvas {
                        id: batteryRing
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter
                        antialiasing: true

                        readonly property bool avail: typeof batteryMonitor !== "undefined" && batteryMonitor.available
                        readonly property int pct: avail ? batteryMonitor.percentage : 0
                        readonly property bool chg: avail && batteryMonitor.charging
                        readonly property bool isFull: avail && batteryMonitor.full

                        onAvailChanged: requestPaint()
                        onPctChanged: requestPaint()
                        onChgChanged: requestPaint()
                        onIsFullChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            var cx = 9
                            var cy = 9
                            var r = 6.8

                            // Background track ring
                            ctx.strokeStyle = avail ? "#330F172A" : "#220F172A"
                            ctx.lineWidth = 2.3
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                            ctx.stroke()

                            if (avail && pct > 0) {
                                var ringColor = "#0f172a"
                                if (chg || isFull) {
                                    ringColor = "#16a34a"
                                } else if (pct <= 15) {
                                    ringColor = "#dc2626"
                                }

                                ctx.strokeStyle = ringColor
                                ctx.beginPath()
                                var start = -Math.PI / 2
                                var end = start + (Math.PI * 2 * (pct / 100.0))
                                ctx.arc(cx, cy, r, start, end, false)
                                ctx.stroke()

                                // Subtle charging dot in center when charging
                                if (chg) {
                                    ctx.fillStyle = "#16a34a"
                                    ctx.beginPath()
                                    ctx.arc(cx, cy, 2.2, 0, Math.PI * 2, false)
                                    ctx.fill()
                                }
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (typeof batteryMonitor !== "undefined" && batteryMonitor.available)
                              ? (batteryMonitor.percentage + "%")
                              : "AC"
                        color: (typeof batteryMonitor !== "undefined" && batteryMonitor.available &&
                                !batteryMonitor.charging && batteryMonitor.percentage <= 15)
                               ? "#dc2626"
                               : "#0f172a"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: batMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panelRoot.batteryClicked()
                }
            }
        }

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "bell"
            hasBadge: panelRoot.hasUnreadNotifications
            onClicked: panelRoot.bellClicked()
        }

        Text {
            id: dateTimeText
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 4
            text: shellController.dateTimeText
            color: "#0f172a"
            font.pixelSize: 13
            font.weight: Font.Medium
        }
    }
}
