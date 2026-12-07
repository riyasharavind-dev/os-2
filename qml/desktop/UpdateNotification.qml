import QtQuick

/**
 * @brief Non-intrusive desktop notification toast for available OS updates.
 */
Rectangle {
    id: toastRoot

    signal openUpdateSettings()
    signal updateNowRequested()
    signal dismissed()

    width: 348
    height: toastCol.implicitHeight + 24
    radius: 14

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#F2F6FAFF" }
        GradientStop { position: 1.0; color: "#E6E4F0FC" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    // Consume clicks inside toast
    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: toastCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        Row {
            width: parent.width
            spacing: 8

            Rectangle {
                width: 10
                height: 10
                radius: 5
                anchors.verticalCenter: parent.verticalCenter
                color: "#007aff"
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "System Update Available"
                color: "#0f172a"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
        }

        Text {
            width: parent.width
            text: "A new update is available for your OS."
            color: "#334155"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Row {
            anchors.right: parent.right
            spacing: 8

            Rectangle {
                width: 68
                height: 26
                radius: 7
                color: dismissMouse.containsMouse ? "#220f172a" : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "Dismiss"
                    color: "#475569"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: dismissMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toastRoot.dismissed()
                }
            }

            Rectangle {
                width: 96
                height: 26
                radius: 7
                color: openMouse.containsMouse ? "#220f172a" : "#140f172a"

                Text {
                    anchors.centerIn: parent
                    text: "Open Settings"
                    color: "#0f172a"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: openMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toastRoot.openUpdateSettings()
                }
            }

            Rectangle {
                width: 92
                height: 26
                radius: 7
                color: updateNowMouse.containsMouse ? "#0066d6" : "#007aff"

                Text {
                    anchors.centerIn: parent
                    text: "Update Now"
                    color: "#ffffff"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: updateNowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toastRoot.updateNowRequested()
                }
            }
        }
    }
}
