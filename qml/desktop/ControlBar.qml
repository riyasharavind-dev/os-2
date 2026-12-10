import QtQuick
import "../theme" as Design
import "../components"

Item {
    id: root
    objectName: "controlBarRoot"

    implicitWidth: 320
    implicitHeight: Design.Theme.dimensions.bottomBarHeight
    property bool hasUnreadNotifications: false
    property bool controlsActive: false

    readonly property string clockLabel: {
        if (typeof shellController === "undefined" || !shellController.clockDateText
                || !shellController.clockWeekdayText || !shellController.clockTime24Text) {
            return ""
        }
        var parts = shellController.clockDateText.split(" ")
        return shellController.clockWeekdayText.substring(0, 3) + " "
                + (parts.length ? parts[0].substring(0, 3) : "") + " "
                + parts.slice(1).join(" ") + " " + shellController.clockTime24Text
    }

    signal controlsClicked()
    signal batteryClicked()
    signal bellClicked()

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 42
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Item {
            objectName: "controlBarControls"
            width: 24
            height: 28

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: controlsMouse.containsMouse || root.controlsActive
                       ? Design.Theme.colors.surfaceHover : "transparent"
            }

            PhosphorIcon {
                objectName: "controlBarControlsIcon"
                anchors.centerIn: parent
                name: "controls"
                weight: root.controlsActive ? "fill" : "regular"
                iconSize: 18
            }

            MouseArea {
                id: controlsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.controlsClicked()
            }
        }

        Item {
            objectName: "controlBarBattery"
            width: batteryRow.implicitWidth
            height: 26

            Row {
                id: batteryRow
                anchors.centerIn: parent
                spacing: 7

                Canvas {
                    id: batteryRing
                    objectName: "controlBarBatteryIndicator"
                    width: 16
                    height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    antialiasing: true

                    readonly property bool available:
                        typeof batteryMonitor !== "undefined" && batteryMonitor.available
                    readonly property int percentage: available ? batteryMonitor.percentage : 0

                    onAvailableChanged: requestPaint()
                    onPercentageChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        ctx.strokeStyle = Design.Theme.colors.indicatorTrack
                        ctx.lineWidth = 2.1
                        ctx.lineCap = "round"
                        ctx.beginPath()
                        ctx.arc(8, 8, 6, 0, Math.PI * 2, false)
                        ctx.stroke()

                        if (available && percentage > 0) {
                            ctx.strokeStyle = Design.Theme.colors.textPrimary
                            ctx.beginPath()
                            ctx.arc(8, 8, 6, -Math.PI / 2,
                                    -Math.PI / 2 + Math.PI * 2 * Math.min(percentage, 100) / 100,
                                    false)
                            ctx.stroke()
                        }
                    }
                }

                Connections {
                    target: Design.Theme
                    function onModeChanged() {
                        batteryRing.requestPaint()
                    }
                }

                Text {
                    objectName: "controlBarBatteryPercentage"
                    anchors.verticalCenter: parent.verticalCenter
                    text: typeof batteryMonitor !== "undefined" && batteryMonitor.available
                          ? batteryMonitor.percentage + "%" : "AC"
                    color: Design.Theme.colors.textPrimary
                    font.family: Design.Theme.typography.family
                    font.pixelSize: 12
                    font.weight: Design.Theme.typography.semibold
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.batteryClicked()
            }
        }

        Item {
            objectName: "controlBarNotifications"
            width: 24
            height: 28

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: notificationMouse.containsMouse
                       ? Design.Theme.colors.surfaceHover : "transparent"
            }

            PhosphorIcon {
                objectName: "controlBarNotificationsIcon"
                anchors.centerIn: parent
                name: "notifications"
                weight: root.hasUnreadNotifications ? "fill" : "regular"
                iconSize: 18
            }

            Rectangle {
                visible: root.hasUnreadNotifications
                width: 6
                height: 6
                radius: 3
                color: Design.Theme.colors.accent
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 3
                anchors.rightMargin: 3
            }

            MouseArea {
                id: notificationMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.bellClicked()
            }
        }

        Text {
            objectName: "controlBarClock"
            anchors.verticalCenter: parent.verticalCenter
            text: root.clockLabel
            color: Design.Theme.colors.textPrimary
            font.family: Design.Theme.typography.family
            font.pixelSize: 16
            font.weight: Design.Theme.typography.medium
        }
    }
}