import QtQuick

/**
 * @brief Crisp vector icon renderer for the desktop Control Bar.
 *
 * Supported iconName values: "wifi", "search", "profile", "controls", "bell".
 */
Item {
    id: iconRoot

    property string iconName: ""
    property color iconColor: "#0f172a"
    property color hoverColor: "#220f172a"
    property bool hasBadge: false
    property bool hovered: mouseArea.containsMouse

    signal clicked()

    implicitWidth: 26
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: 6
        color: iconRoot.hovered ? iconRoot.hoverColor : "transparent"

        Behavior on color {
            ColorAnimation { duration: 120 }
        }
    }

    Canvas {
        id: canvas
        width: 18
        height: 18
        anchors.centerIn: parent
        antialiasing: true
        property color paintColor: iconRoot.iconColor
        property string paintIconName: iconRoot.iconName
        onPaintColorChanged: requestPaint()
        onPaintIconNameChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = iconRoot.iconColor
            ctx.fillStyle = iconRoot.iconColor
            ctx.lineCap = "round"
            ctx.lineJoin = "round"

            if (iconRoot.iconName === "wifi") {
                var cx = 9
                var cy = 14.5
                ctx.lineWidth = 1.7

                // Outer arc
                ctx.beginPath()
                ctx.arc(cx, cy, 10.5, -Math.PI * 0.78, -Math.PI * 0.22, false)
                ctx.stroke()

                // Middle arc
                ctx.beginPath()
                ctx.arc(cx, cy, 7.0, -Math.PI * 0.78, -Math.PI * 0.22, false)
                ctx.stroke()

                // Inner arc
                ctx.beginPath()
                ctx.arc(cx, cy, 3.6, -Math.PI * 0.78, -Math.PI * 0.22, false)
                ctx.stroke()

                // Bottom dot
                ctx.beginPath()
                ctx.arc(cx, cy, 1.35, 0, Math.PI * 2, false)
                ctx.fill()
            } else if (iconRoot.iconName === "search") {
                ctx.lineWidth = 1.8
                // Lens circle
                ctx.beginPath()
                ctx.arc(7.6, 7.6, 4.9, 0, Math.PI * 2, false)
                ctx.stroke()

                // Handle
                ctx.beginPath()
                ctx.moveTo(11.3, 11.3)
                ctx.lineTo(15.6, 15.6)
                ctx.stroke()
            } else if (iconRoot.iconName === "profile") {
                ctx.lineWidth = 1.65
                // Outer circle
                ctx.beginPath()
                ctx.arc(9, 9, 7.2, 0, Math.PI * 2, false)
                ctx.stroke()

                // Head
                ctx.beginPath()
                ctx.arc(9, 6.7, 2.2, 0, Math.PI * 2, false)
                ctx.fill()

                // Shoulders arc clipped inside circle
                ctx.beginPath()
                ctx.arc(9, 14.2, 4.5, Math.PI * 1.18, Math.PI * 1.82, false)
                ctx.fill()
            } else if (iconRoot.iconName === "controls") {
                // Top pill (outlined, knob on left)
                ctx.lineWidth = 1.5
                ctx.beginPath()
                ctx.roundedRect(2.0, 2.2, 14.0, 6.0, 3.0, 3.0)
                ctx.stroke()

                ctx.beginPath()
                ctx.arc(5.2, 5.2, 1.7, 0, Math.PI * 2, false)
                ctx.fill()

                // Bottom pill (filled, knob cutout on right)
                ctx.beginPath()
                ctx.roundedRect(2.0, 10.0, 14.0, 6.0, 3.0, 3.0)
                ctx.fill()

                ctx.fillStyle = "#e6f2ff"
                ctx.beginPath()
                ctx.arc(12.8, 13.0, 1.7, 0, Math.PI * 2, false)
                ctx.fill()
            } else if (iconRoot.iconName === "bell") {
                ctx.lineWidth = 1.65
                // Bell dome & flare
                ctx.beginPath()
                ctx.moveTo(4.0, 13.0)
                ctx.lineTo(14.0, 13.0)
                ctx.moveTo(5.0, 13.0)
                ctx.lineTo(5.4, 8.2)
                ctx.arc(9.0, 8.2, 3.6, Math.PI, 0, false)
                ctx.lineTo(13.0, 13.0)
                ctx.stroke()

                // Clapper
                ctx.beginPath()
                ctx.arc(9.0, 14.5, 1.3, 0, Math.PI, false)
                ctx.stroke()

                // Top knob
                ctx.beginPath()
                ctx.arc(9.0, 3.5, 0.9, 0, Math.PI * 2, false)
                ctx.fill()
            }
        }
    }

    Rectangle {
        visible: iconRoot.hasBadge
        width: 6
        height: 6
        radius: 3
        color: "#007aff"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 3
        anchors.rightMargin: 3
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: iconRoot.clicked()
    }
}
