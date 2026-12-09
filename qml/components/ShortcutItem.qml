import QtQuick
import QtQuick.Controls

Item {
    id: shortcutItem
    width: 60
    height: 80
    property string url: ""
    property string title: ""
    property bool isAddSite: false

    // Icon container
    Rectangle {
        id: iconContainer
        width: 48
        height: 48
        radius: 12
        color: isAddSite ? "#4a4a4a" : "transparent"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top

        // Favicon placeholder
        Rectangle {
            width: 32
            height: 32
            radius: 8
            color: "#5a5a5a"
            anchors.centerIn: parent

            Text {
                anchors.centerIn: parent
                text: parent.isAddSite ? "+" : title.charAt(0)
                font.pixelSize: 16
                color: "#ffffff"
            }
        }
    }

    // Website title
    Text {
        text: parent.title
        anchors.top: iconContainer.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        font.pixelSize: 11
        color: "#ffffff"
        elide: Text.ElideRight
        width: 60
        horizontalAlignment: Text.AlignHCenter
    }

    // Hover effect
    HoverHandler {
        id: hoverHandler
    }

    // Click handler
    MouseArea {
        anchors.fill: parent
        cursor: Qt.PointingHandCursor
        onClicked: {
            if (parent.url !== "") {
                // Navigate to the site
                browserController.navigate(parent.url)
            } else if (parent.isAddSite) {
                // Add site functionality
                console.log("Add site clicked - implement shortcut manager")
            }
        }
    }

    // Hover animation
    states: [
        State {
            name: "hovered"
            when: hoverHandler.hovered
            PropertyChanges { target: iconContainer; color: "rgba(255, 255, 255, 0.1)" }
        }
    ]

    transitions: Transition {
        NumberAnimation { properties: "color"; duration: 150 }
    }
}