import QtQuick

/**
 * @brief Right-edge macOS-inspired Notification Center panel.
 */
Rectangle {
    id: panelRoot

    property bool open: false
    property var notifications: []

    signal closeRequested()

    width: 340
    radius: 18
    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0

    anchors.top: parent ? parent.top : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.right: parent ? parent.right : undefined
    anchors.topMargin: 58
    anchors.bottomMargin: 62
    anchors.rightMargin: open ? 16 : -(width + 24)

    Behavior on anchors.rightMargin {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#99E4EFFB" }
        GradientStop { position: 1.0; color: "#80D2E3F7" }
    }

    border.width: 1
    border.color: "#8CFFFFFF"

    // Subtle outer border
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: parent.radius + 1
        color: "transparent"
        border.width: 1
        border.color: "#220f172a"
        z: -1
    }

    // Consume clicks inside panel
    MouseArea {
        anchors.fill: parent
    }

    // Header
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 14
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 28

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            text: "Notifications"
            color: "#0f172a"
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }

        Rectangle {
            visible: panelRoot.notifications && panelRoot.notifications.length > 0
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            width: clearLabel.implicitWidth + 16
            height: 22
            radius: 11
            color: clearMouse.containsMouse ? "#330f172a" : "#1C0f172a"

            Text {
                id: clearLabel
                anchors.centerIn: parent
                text: "Clear All"
                color: "#1e293b"
                font.pixelSize: 11
                font.weight: Font.Medium
            }

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: notificationManager.clearAll()
            }
        }
    }

    // Empty state
    Text {
        anchors.centerIn: parent
        visible: !panelRoot.notifications || panelRoot.notifications.length === 0
        text: "No Notifications"
        color: "#475569"
        font.pixelSize: 13
        font.weight: Font.Medium
    }

    // Notification cards list
    ListView {
        id: notifList
        anchors.top: headerBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: 10
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 12
        clip: true
        spacing: 10
        visible: panelRoot.notifications && panelRoot.notifications.length > 0
        model: panelRoot.notifications

        delegate: Rectangle {
            id: card
            width: notifList.width
            height: cardCol.implicitHeight + 22
            radius: 15

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: cardMouse.containsMouse ? "#EBF6FAFF" : "#D4EDF5FE" }
                GradientStop { position: 1.0; color: cardMouse.containsMouse ? "#E0E6F1FC" : "#BFE0EEFC" }
            }

            border.width: 1
            border.color: "#A6FFFFFF"

            MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: notificationManager.openNotification(modelData.id)
            }

            Column {
                id: cardCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                spacing: 4

                // Top row: icon + source + time + unread dot + dismiss
                Item {
                    width: parent.width
                    height: 18

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#007aff"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.source ? modelData.source.charAt(0).toUpperCase() : "S"
                                color: "#ffffff"
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.source ? modelData.source.toUpperCase() : "SYSTEM"
                            color: "#475569"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.4
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            visible: !modelData.read
                            width: 6
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#007aff"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.timeText ? modelData.timeText : ""
                            color: "#64748b"
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            color: dismissMouse.containsMouse ? "#330f172a" : "#180f172a"

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: "#334155"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                id: dismissMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notificationManager.dismissNotification(modelData.id)
                            }
                        }
                    }
                }

                // Title
                Text {
                    width: parent.width
                    text: modelData.title ? modelData.title : ""
                    color: "#0f172a"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                // Message
                Text {
                    width: parent.width
                    visible: modelData.message && modelData.message.length > 0
                    text: modelData.message ? modelData.message : ""
                    color: "#1e293b"
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }
    }
}
