import QtQuick
import QtQuick.Controls
import "../theme" as Design
import "../components" as Components

Item {
    id: root

    property string label: ""
    property string iconName: "brightness"
    property int value: 0
    property bool available: false
    property real previewValue: value
    property bool dragging: false

    signal valueRequested(int value)

    onValueChanged: {
        if (!dragging) {
            previewValue = value
        }
    }

    Components.PhosphorIcon {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        name: root.iconName
        iconSize: 20
        opacity: root.available ? 1.0 : 0.48
    }

    Rectangle {
        id: track
        objectName: "controlCenterSliderTrack"
        anchors.left: parent.left
        anchors.leftMargin: 30
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 4
        radius: 2
        color: root.available
               ? Design.Theme.colors.controlCenterSliderTrack
               : Design.Theme.colors.disabled

        Rectangle {
            width: parent.width * Math.max(0, Math.min(100, root.previewValue)) / 100
            height: parent.height
            radius: parent.radius
            color: root.available
                   ? Design.Theme.colors.controlCenterSliderFill
                   : Design.Theme.colors.disabled
        }
    }

    MouseArea {
        id: dragArea
        anchors.left: track.left
        anchors.right: track.right
        anchors.verticalCenter: parent.verticalCenter
        height: 28
        hoverEnabled: true
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: Accessible.Slider
        Accessible.name: root.label
        Accessible.description: root.available
                                ? root.label + ", " + Math.round(root.previewValue) + " percent"
                                : root.label + " control is unavailable"

        ToolTip.visible: containsMouse && !root.available
        ToolTip.text: root.label + " control is unavailable on this system."
        ToolTip.delay: 350

        function updatePreview(xPosition) {
            root.previewValue = Math.round(Math.max(0, Math.min(1, xPosition / width)) * 100)
        }

        onPressed: function(mouse) {
            if (!root.available) return
            root.dragging = true
            updatePreview(mouse.x)
        }
        onPositionChanged: function(mouse) {
            if (pressed && root.available) updatePreview(mouse.x)
        }
        onReleased: {
            if (!root.available) return
            root.dragging = false
            root.valueRequested(Math.round(root.previewValue))
        }
        onCanceled: root.dragging = false
    }
}
