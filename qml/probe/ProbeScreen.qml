import QtQuick

Rectangle {
    id: root
    visible: true
    width: 1280
    height: 720
    color: "#0b0f17"
    focus: true

    property string lastKeyText: "Press any key to test input (Esc or Q to exit)"
    property string pointerText: "Move or click mouse/pointer to test input"

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            Qt.quit()
            return
        }
        lastKeyText = "Key received: key=0x" + event.key.toString(16) +
                      (event.text ? " ('" + event.text + "')" : "")
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: function(mouse) {
            pointerText = "Pointer: (" + Math.round(mouse.x) + ", " + Math.round(mouse.y) + ")"
        }
        onClicked: function(mouse) {
            pointerText = "Click at (" + Math.round(mouse.x) + ", " + Math.round(mouse.y) + ")"
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 16

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "OS Display & Input Probe"
            color: "#f8fafc"
            font.pixelSize: 28
            font.weight: Font.Medium
        }

        Rectangle {
            width: 520
            height: 1
            color: "#334155"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Qt Platform: " + probePlatform + " | Resolution: " + probeResolution
            color: "#94a3b8"
            font.pixelSize: 16
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "DRM Driver: " + (probeDrmDriver ? probeDrmDriver : "none") +
                  " | Connector: " + (probeConnector ? probeConnector : "none")
            color: "#94a3b8"
            font.pixelSize: 16
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.lastKeyText
            color: "#38bdf8"
            font.pixelSize: 16
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.pointerText
            color: "#34d399"
            font.pixelSize: 16
        }
    }
}
