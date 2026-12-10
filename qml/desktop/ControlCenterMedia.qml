import QtQuick
import QtQuick.Controls
import "../theme" as Design
import "../components" as Components

Item {
    id: root
    property var audioBackend: null

    Rectangle {
        anchors.fill: parent
        radius: Design.Theme.dimensions.controlCenterCardRadius
        color: Design.Theme.colors.controlCenterCard
        border.width: Design.Theme.dimensions.borderWidth
        border.color: Design.Theme.colors.border
    }

    Rectangle {
        x: 7
        y: 7
        width: 40
        height: 40
        radius: Design.Theme.dimensions.controlCenterTileRadius
        color: Design.Theme.colors.controlCenterTileActive
        Components.PhosphorIcon {
            anchors.centerIn: parent
            name: "media"
            iconSize: 22
        }
    }

    Components.PhosphorIcon {
        id: mediaActionIcon
        objectName: "controlCenterMediaIcon"
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 9
        anchors.topMargin: 10
        name: "media"
        iconSize: 18
        opacity: root.audioBackend !== null && root.audioBackend.mediaAvailable ? 1.0 : 0.42
    }

    Text {
        objectName: "controlCenterMediaTitle"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        anchors.bottomMargin: 9
        text: root.audioBackend !== null && root.audioBackend.mediaAvailable
              ? (root.audioBackend.mediaTitle.length > 0 ? root.audioBackend.mediaTitle : "Now playing")
              : "Not playing"
        color: Design.Theme.colors.textPrimary
        font.family: Design.Theme.typography.family
        font.pixelSize: Design.Theme.typography.small
        elide: Text.ElideRight
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.audioBackend !== null && root.audioBackend.mediaAvailable
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Media playback"
        Accessible.description: root.audioBackend !== null && root.audioBackend.mediaAvailable
                                ? "Click to play or pause the active media session."
                                : "No active media session."
        ToolTip.visible: containsMouse
        ToolTip.text: Accessible.description
        ToolTip.delay: 350
        onClicked: root.audioBackend.mediaPlayPause()
    }
}
