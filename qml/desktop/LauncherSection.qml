import QtQuick
import "../theme" as Design
import "../components"

Item {
    id: root
    objectName: "launcherSection"

    property bool active: false
    signal clicked()

    implicitWidth: 48
    implicitHeight: Design.Theme.dimensions.bottomBarHeight

    Rectangle {
        width: Design.Theme.dimensions.controlSize
        height: width
        radius: Design.Theme.dimensions.cornerSmall
        anchors.centerIn: parent
        color: root.active
               ? Design.Theme.colors.surfaceSelected
               : (mouse.containsMouse ? Design.Theme.colors.surfaceHover : "transparent")

        PhosphorIcon {
            objectName: "launcherGlyph"
            anchors.centerIn: parent
            name: "launcher"
            weight: root.active ? "fill" : "regular"
            iconSize: 20
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.clicked()
        }
    }
}