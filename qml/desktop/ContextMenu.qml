import QtQuick

/**
 * @brief Desktop right-click context menu matching the OS glass aesthetic.
 */
Rectangle {
    id: menuRoot

    signal actionTriggered(string actionId)
    signal closeRequested()

    width: 196
    height: menuCol.implicitHeight + 12
    radius: 12

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#EEF5FAFF" }
        GradientStop { position: 1.0; color: "#E0E6F2FC" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    // Consume clicks inside menu
    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: menuCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 6
        spacing: 2

        Repeater {
            model: [
                { id: "new_folder", label: "New Folder", divider: false },
                { id: "refresh", label: "Refresh", divider: true },
                { id: "display_settings", label: "Display Settings", divider: false },
                { id: "personalize", label: "Personalize", divider: false }
            ]

            Column {
                width: menuCol.width
                spacing: 4

                Rectangle {
                    width: parent.width
                    height: 30
                    radius: 7
                    color: itemMouse.containsMouse ? "#007aff" : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        text: modelData.label
                        color: itemMouse.containsMouse ? "#ffffff" : "#0f172a"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menuRoot.actionTriggered(modelData.id)
                            menuRoot.closeRequested()
                        }
                    }
                }

                Rectangle {
                    visible: modelData.divider
                    width: parent.width - 16
                    height: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "#1F0f172a"
                }
            }
        }
    }
}
