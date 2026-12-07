import QtQuick

/**
 * @brief Minimal App Menu Launcher button at the bottom-left of the desktop.
 */
Rectangle {
    id: launcherRoot

    property bool active: false
    signal toggled()

    width: 36
    height: 36
    radius: 18

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: launcherRoot.active ? "#F2FFFFFF" : "#D9E8F6FF" }
        GradientStop { position: 1.0; color: launcherRoot.active ? "#E6DCEEFF" : "#BFE0EFFC" }
    }

    border.width: 1
    border.color: launcherRoot.active ? "#CCFFFFFF" : "#99FFFFFF"

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: mouseArea.containsMouse ? "#180f172a" : "transparent"
    }

    // Minimal 3x3 application-grid icon
    Grid {
        anchors.centerIn: parent
        columns: 3
        spacing: 3

        Repeater {
            model: 9
            Rectangle {
                width: 3.5
                height: 3.5
                radius: 1
                color: "#0f172a"
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: launcherRoot.toggled()
    }
}
