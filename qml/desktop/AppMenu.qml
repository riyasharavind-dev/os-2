import QtQuick

/**
 * @brief Dynamic App Menu displaying installed Linux applications.
 */
Rectangle {
    id: menuRoot

    property var apps: []
    signal closeRequested()

    width: 348
    height: apps.length > 0 ? Math.min(360, appGrid.implicitHeight + 36) : 110
    radius: 16

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#EBF4FAFF" }
        GradientStop { position: 1.0; color: "#D9DCECF8" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    // Prevent clicks inside the menu from bubbling to the desktop backdrop
    MouseArea {
        anchors.fill: parent
    }

    Text {
        anchors.centerIn: parent
        visible: menuRoot.apps.length === 0
        text: "No applications installed"
        color: "#334155"
        font.pixelSize: 13
        font.weight: Font.Medium
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 18
        contentWidth: width
        contentHeight: appGrid.implicitHeight
        clip: true
        visible: menuRoot.apps.length > 0

        Grid {
            id: appGrid
            width: parent.width
            columns: 4
            columnSpacing: 12
            rowSpacing: 14

            Repeater {
                model: menuRoot.apps

                Item {
                    width: (appGrid.width - (appGrid.columns - 1) * appGrid.columnSpacing) / appGrid.columns
                    height: 70

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: itemMouse.containsMouse ? "#220f172a" : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        spacing: 6

                        Rectangle {
                            width: 38
                            height: 38
                            radius: 10
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#330f172a"
                            visible: !modelData.iconUrl || modelData.iconUrl.length === 0

                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "A"
                                color: "#0f172a"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }
                        }

                        Image {
                            width: 38
                            height: 38
                            anchors.horizontalCenter: parent.horizontalCenter
                            source: modelData.iconUrl ? modelData.iconUrl : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: modelData.iconUrl && modelData.iconUrl.length > 0
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: modelData.name ? modelData.name : ""
                            color: "#0f172a"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.exec) {
                                appRegistry.launch(modelData.exec)
                            }
                            menuRoot.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
