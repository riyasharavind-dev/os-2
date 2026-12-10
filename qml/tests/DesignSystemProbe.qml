import QtQuick
import "../theme" as Design
import "../icons" as Icons

QtObject {
    property string currentMode: Design.Theme.mode
    property color barColor: Design.Theme.colors.barBackground
    property url unknownIcon: Icons.IconRegistry.source("not-registered", "fill", currentMode)

    function setMode(value) {
        Design.Theme.setMode(value)
    }
}
