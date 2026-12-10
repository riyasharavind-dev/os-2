import QtQuick
import "../theme" as Design
import "../components"

Item {
    id: root

    property string iconName: "unknown"
    property color iconColor: Design.Theme.colors.textPrimary
    property color hoverColor: Design.Theme.colors.surfaceHover
    property bool hasBadge: false
    property bool hovered: mouseArea.containsMouse

    signal clicked()

    implicitWidth: 26
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: Design.Theme.dimensions.cornerSmall
        color: root.hovered ? root.hoverColor : "transparent"
    }

    PhosphorIcon {
        anchors.centerIn: parent
        name: root.iconName
        iconSize: 18
    }

    Rectangle {
        visible: root.hasBadge
        width: 6
        height: 6
        radius: 3
        color: Design.Theme.colors.accent
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 3
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}