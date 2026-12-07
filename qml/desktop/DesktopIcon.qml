import QtQuick

/**
 * @brief Modular desktop icon with folder graphic, selection state, and double-click action.
 */
Item {
    id: iconRoot

    property string label: "Files"
    property bool selected: false
    property string sizeMode: "medium"

    signal clicked()
    signal doubleClicked()

    width: sizeMode === "large" ? 104 : (sizeMode === "small" ? 68 : 84)
    height: sizeMode === "large" ? 112 : (sizeMode === "small" ? 76 : 92)

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: iconRoot.selected
               ? "#403b82f6"
               : (mouseArea.containsMouse ? "#26ffffff" : "transparent")
        border.width: iconRoot.selected ? 1 : 0
        border.color: "#8093c5fd"
    }

    Column {
        anchors.centerIn: parent
        spacing: 6

        Canvas {
            id: folderCanvas
            width: iconRoot.sizeMode === "large" ? 64 : (iconRoot.sizeMode === "small" ? 40 : 52)
            height: iconRoot.sizeMode === "large" ? 54 : (iconRoot.sizeMode === "small" ? 34 : 44)
            anchors.horizontalCenter: parent.horizontalCenter
            antialiasing: true
            onWidthChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.save()
                ctx.scale(width / 52.0, height / 44.0)

                // Back folder tab
                ctx.fillStyle = "#3b82f6"
                ctx.beginPath()
                ctx.roundedRect(3, 4, 20, 10, 3, 3)
                ctx.fill()

                // Back plate
                ctx.fillStyle = "#2563eb"
                ctx.beginPath()
                ctx.roundedRect(3, 8, 46, 32, 6, 6)
                ctx.fill()

                // Front folder body
                var grad = ctx.createLinearGradient(0, 12, 0, 40)
                grad.addColorStop(0, "#7dd3fc")
                grad.addColorStop(1, "#38bdf8")
                ctx.fillStyle = grad
                ctx.beginPath()
                ctx.roundedRect(3, 13, 46, 27, 6, 6)
                ctx.fill()

                // Top highlight edge
                ctx.strokeStyle = "#99ffffff"
                ctx.lineWidth = 1
                ctx.beginPath()
                ctx.moveTo(7, 14)
                ctx.lineTo(45, 14)
                ctx.stroke()
                ctx.restore()
            }
        }

        // Label with subtle shadow for readability over wallpaper
        Item {
            width: 76
            height: labelText.implicitHeight
            anchors.horizontalCenter: parent.horizontalCenter

            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: iconRoot.label
                color: "#80000000"
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            Text {
                id: labelText
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: iconRoot.label
                color: "#f8fafc"
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: iconRoot.clicked()
        onDoubleClicked: iconRoot.doubleClicked()
    }
}
