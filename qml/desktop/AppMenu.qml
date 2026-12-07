import QtQuick

/**
 * @brief Full-screen Launchpad-style App Menu displaying dynamically discovered applications.
 */
Rectangle {
    id: menuRoot

    property var apps: []
    signal closeRequested()

    radius: 24

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#EBEEF6FF" }
        GradientStop { position: 1.0; color: "#D6D8E8FA" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    // Subtle outer border for separation against any wallpaper
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: parent.radius + 1
        color: "transparent"
        border.width: 1
        border.color: "#280f172a"
        z: -1
    }

    // Consume clicks inside the launcher panel
    MouseArea {
        anchors.fill: parent
    }

    Text {
        id: headerTitle
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 24
        anchors.leftMargin: 32
        text: "Applications"
        color: "#0f172a"
        font.pixelSize: 18
        font.weight: Font.DemiBold
    }

    Text {
        anchors.centerIn: parent
        visible: !menuRoot.apps || menuRoot.apps.length === 0
        text: "No applications installed"
        color: "#334155"
        font.pixelSize: 14
        font.weight: Font.Medium
    }

    Flickable {
        id: gridArea
        anchors.top: headerTitle.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: 20
        anchors.leftMargin: 32
        anchors.rightMargin: 32
        anchors.bottomMargin: 28
        contentWidth: width
        contentHeight: appGrid.implicitHeight
        clip: true
        visible: menuRoot.apps && menuRoot.apps.length > 0

        readonly property int targetCellWidth: 144
        readonly property int colGap: 20
        readonly property int cols: Math.max(3, Math.floor((width + colGap) / (targetCellWidth + colGap)))

        Grid {
            id: appGrid
            width: parent.width
            columns: gridArea.cols
            columnSpacing: gridArea.colGap
            rowSpacing: 24

            Repeater {
                model: menuRoot.apps

                Item {
                    width: (appGrid.width - (appGrid.columns - 1) * appGrid.columnSpacing) / appGrid.columns
                    height: 112

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: itemMouse.containsMouse ? "#220f172a" : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 12
                        spacing: 10

                        // Fallback monogram tile for apps without a raster icon
                        Rectangle {
                            width: 64
                            height: 64
                            radius: 16
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#2B0f172a"
                            visible: !modelData.iconUrl || modelData.iconUrl.length === 0

                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "A"
                                color: "#0f172a"
                                font.pixelSize: 24
                                font.weight: Font.DemiBold
                            }
                        }

                        // Discovered application icon
                        Image {
                            width: 64
                            height: 64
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
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            appRegistry.launchEntry(modelData)
                            menuRoot.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
