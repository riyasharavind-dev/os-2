import QtQuick
import "../theme" as Design
import "../icons" as Icons

Item {
    id: root

    property string name: "unknown"
    property string weight: "regular"
    property int iconSize: Design.Theme.dimensions.iconMedium
    readonly property url sourceUrl: Icons.IconRegistry.source(name, weight, Design.Theme.mode)

    implicitWidth: iconSize
    implicitHeight: iconSize

    Image {
        id: glyph
        objectName: "phosphorGlyphImage"
        anchors.fill: parent
        source: root.sourceUrl
        sourceSize.width: root.iconSize * 2
        sourceSize.height: root.iconSize * 2
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: true
        smooth: true
        visible: status === Image.Ready

        onStatusChanged: {
            if (status === Image.Error) {
                console.warn("Phosphor icon failed:", root.name)
            }
        }
    }

    Text {
        anchors.fill: parent
        visible: glyph.status === Image.Error
        text: "?"
        color: Design.Theme.colors.textPrimary
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: Design.Theme.typography.family
        font.pixelSize: root.iconSize * 0.8
    }
}