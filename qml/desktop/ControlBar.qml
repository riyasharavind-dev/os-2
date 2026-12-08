import QtQuick

/**
 * @brief Floating desktop Control Bar positioned at the bottom-right corner.
 *
 * Displays Wi-Fi, Search, User Profile, System Controls, and live date/time.
 */
Rectangle {
    id: barRoot

    property bool hasUnreadNotifications: false

    signal wifiClicked()
    signal searchClicked()
    signal profileClicked()
    signal controlsClicked()
    signal bellClicked()

    height: 36
    width: contentRow.implicitWidth + 28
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
        id: contentRow
        anchors.centerIn: parent
        spacing: 12

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "wifi"
            onClicked: barRoot.wifiClicked()
        }

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "search"
            onClicked: barRoot.searchClicked()
        }

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "profile"
            onClicked: barRoot.profileClicked()
        }

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "controls"
            onClicked: barRoot.controlsClicked()
        }

        ControlBarIcon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "bell"
            hasBadge: barRoot.hasUnreadNotifications
            onClicked: barRoot.bellClicked()
        }

        Text {
            id: dateTimeText
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 6
            text: shellController.dateTimeText
            color: "#0f172a"
            font.pixelSize: 13
            font.weight: Font.Medium
        }
    }
}
