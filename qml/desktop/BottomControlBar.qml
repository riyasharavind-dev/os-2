import QtQuick

/**
 * @brief Bottom-center Control Bar containing the Launcher button and
 * dynamically managed running application icons.
 */
Rectangle {
    id: bottomBarRoot

    property var runningWindows: []
    property bool launcherActive: false

    signal launcherClicked()
    signal windowClicked(int windowId)

    height: 36
    width: barRow.implicitWidth + 16
    radius: 18

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: "#D9E8F6FF" }
        GradientStop { position: 0.55; color: "#CCF2F7FC" }
        GradientStop { position: 1.0; color: "#BFE0EFFC" }
    }

    border.width: 1
    border.color: "#99FFFFFF"

    Row {
        id: barRow
        anchors.centerIn: parent
        spacing: 6

        // Launcher button at far-left of Bottom Control Bar
        Rectangle {
            id: launcherItem
            width: 28
            height: 28
            radius: 14
            anchors.verticalCenter: parent.verticalCenter
            color: bottomBarRoot.launcherActive
                   ? "#280f172a"
                   : (launcherMouse.containsMouse ? "#1A0f172a" : "transparent")

            Grid {
                anchors.centerIn: parent
                columns: 3
                spacing: 2.5

                Repeater {
                    model: 9
                    Rectangle {
                        width: 3
                        height: 3
                        radius: 1
                        color: "#0f172a"
                    }
                }
            }

            MouseArea {
                id: launcherMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bottomBarRoot.launcherClicked()
            }
        }

        // Divider between Launcher and running applications
        Rectangle {
            visible: bottomBarRoot.runningWindows && bottomBarRoot.runningWindows.length > 0
            width: 1
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            color: "#260f172a"
        }

        // Dynamic running applications
        Repeater {
            model: bottomBarRoot.runningWindows

            Item {
                width: 30
                height: 30
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool isFocused: Boolean(modelData.active) && !Boolean(modelData.minimized)

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: parent.isFocused
                           ? "#220f172a"
                           : (appMouse.containsMouse ? "#140f172a" : "transparent")
                }

                // Registered application icon
                Image {
                    width: 20
                    height: 20
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    source: modelData.iconUrl ? modelData.iconUrl : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: modelData.iconUrl && modelData.iconUrl.length > 0
                }

                // Fallback monogram if no icon file is registered
                Rectangle {
                    width: 20
                    height: 20
                    radius: 5
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    color: "#2B0f172a"
                    visible: !modelData.iconUrl || modelData.iconUrl.length === 0

                    Text {
                        anchors.centerIn: parent
                        text: modelData.title ? modelData.title.charAt(0).toUpperCase() : "A"
                        color: "#0f172a"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }

                // Active / running indicator dot
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 1
                    width: parent.isFocused ? 10 : 4
                    height: 3
                    radius: 1.5
                    color: parent.isFocused ? "#007aff" : "#64748b"
                }

                MouseArea {
                    id: appMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bottomBarRoot.windowClicked(modelData.windowId)
                }
            }
        }
    }
}
