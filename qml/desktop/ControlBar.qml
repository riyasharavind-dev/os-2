import QtQuick

/**
 * @brief Compact desktop status bar matching the supplied OS Control Bar reference.
 *
 * Launching and running-window controls remain in BottomControlBar.qml.
 */
Rectangle {
    id: panelRoot
    objectName: "controlBarRoot"

    property bool hasUnreadNotifications: false
    readonly property string clockLabel: {
        if (typeof shellController === "undefined") {
            return ""
        }
        var dateParts = shellController.clockDateText.split(" ")
        return shellController.clockWeekdayText.substring(0, 3) + " " +
               dateParts[0].substring(0, 3) + " " + dateParts.slice(1).join(" ") + " " +
               shellController.clockTime24Text
    }

    signal controlsClicked()
    signal batteryClicked()
    signal bellClicked()

    width: 320
    height: 49
    radius: 0
    color: "#E6080808"

    // Compact status/control row
    Row {
        id: rightRow
        anchors.left: parent.left
        anchors.leftMargin: 42
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        ControlBarIcon {
            objectName: "controlBarControls"
            width: 24
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            iconName: "controls"
            iconColor: "#F8FAFC"
            hoverColor: "#26FFFFFF"
            onClicked: panelRoot.controlsClicked()
        }

        // Circular Battery Indicator + External Percentage
        Rectangle {
            width: batteryRowInner.implicitWidth
            height: 26
            radius: 0
            anchors.verticalCenter: parent.verticalCenter
            color: "transparent"

            Row {
                id: batteryRowInner
                anchors.centerIn: parent
                spacing: 7

                Canvas {
                    id: batteryRing
                    width: 16
                    height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    antialiasing: true

                    readonly property bool avail: typeof batteryMonitor !== "undefined" && batteryMonitor.available
                    readonly property int pct: avail ? batteryMonitor.percentage : 0

                    onAvailChanged: requestPaint()
                    onPctChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var cx = 8
                        var cy = 8
                        var r = 6

                        ctx.strokeStyle = "#88F8FAFC"
                        ctx.lineWidth = 2.1
                        ctx.lineCap = "round"
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                        ctx.stroke()

                        if (avail && pct > 0) {
                            ctx.strokeStyle = "#F8FAFC"
                            ctx.beginPath()
                            var start = -Math.PI / 2
                            var end = start + (Math.PI * 2 * (pct / 100.0))
                            ctx.arc(cx, cy, r, start, end, false)
                            ctx.stroke()

                        }
                    }
                }

                Text {
                    objectName: "controlBarBatteryPercentage"
                    anchors.verticalCenter: parent.verticalCenter
                    text: (typeof batteryMonitor !== "undefined" && batteryMonitor.available)
                          ? (batteryMonitor.percentage + "%")
                          : "AC"
                    color: "#F8FAFC"
                    font.pixelSize: 12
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

        ControlBarIcon {
            objectName: "controlBarNotifications"
            width: 24
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            iconName: "bell"
            iconColor: "#F8FAFC"
            hoverColor: "#26FFFFFF"
            hasBadge: panelRoot.hasUnreadNotifications
            onClicked: panelRoot.bellClicked()
        }

        Text {
            id: dateTimeText
            objectName: "controlBarClock"
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 0
            text: panelRoot.clockLabel
            color: "#F8FAFC"
            font.pixelSize: 16
            font.weight: Font.Medium
        }
    }
}
