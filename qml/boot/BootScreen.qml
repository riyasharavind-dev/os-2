import QtQuick

Rectangle {
    id: bootRoot
    anchors.fill: parent
    color: "#0b0f17"

    property real progressValue: 0.0

    Component.onCompleted: {
        progressAnim.start()
        bootTimer.start()
    }

    NumberAnimation {
        id: progressAnim
        target: bootRoot
        property: "progressValue"
        from: 0.0
        to: 1.0
        duration: Math.max(600, shellController.bootMinDurationMs - 150)
        easing.type: Easing.InOutCubic
    }

    Timer {
        id: bootTimer
        interval: Math.max(800, shellController.bootMinDurationMs)
        repeat: false
        onTriggered: shellController.finishBoot()
    }

    Column {
        anchors.centerIn: parent
        spacing: 24

        Image {
            id: logoImage
            anchors.horizontalCenter: parent.horizontalCenter
            width: 96
            height: 96
            source: shellController.logoUrl
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: shellController.osName
            color: "#e2e8f0"
            font.pixelSize: 20
            font.weight: Font.Medium
            font.letterSpacing: 1.2
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 180
            height: 4
            radius: 2
            color: "#1e293b"

            Rectangle {
                height: parent.height
                width: parent.width * bootRoot.progressValue
                radius: 2
                color: "#e2e8f0"
            }
        }
    }
}
