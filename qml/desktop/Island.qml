import QtQuick

/**
 * @brief Always-visible top-center Island pill for centralized OS notifications.
 */
Rectangle {
    id: islandRoot

    property real maxWidth: 480
    readonly property bool active: notificationManager.hasNotification

    height: active ? Math.max(38, notifRow.implicitHeight + 14) : 28
    width: active
           ? Math.min(maxWidth, Math.max(240, notifRow.implicitWidth + 32))
           : 132
    radius: height / 2

    color: "#EB0B0F17"
    border.width: 1
    border.color: active ? "#4D60A5FA" : "#2EFFFFFF"

    // Idle state: compact pill
    Row {
        anchors.centerIn: parent
        spacing: 8
        visible: !islandRoot.active

        Rectangle {
            width: 6
            height: 6
            radius: 3
            anchors.verticalCenter: parent.verticalCenter
            color: "#64748b"
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: shellController.osName
            color: "#cbd5e1"
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }

    // Active notification state
    Row {
        id: notifRow
        anchors.centerIn: parent
        width: Math.min(islandRoot.maxWidth - 32, implicitWidth)
        spacing: 10
        visible: islandRoot.active

        Rectangle {
            width: 8
            height: 8
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            color: "#38bdf8"
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(islandRoot.maxWidth - 52, Math.max(titleRow.implicitWidth, msgText.implicitWidth))
            spacing: 1

            Row {
                id: titleRow
                spacing: 6

                Text {
                    visible: notificationManager.source.length > 0
                    text: notificationManager.source
                    color: "#93c5fd"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Text {
                    visible: notificationManager.source.length > 0 && notificationManager.title.length > 0
                    text: "•"
                    color: "#64748b"
                    font.pixelSize: 11
                }

                Text {
                    text: notificationManager.title
                    color: "#f8fafc"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            Text {
                id: msgText
                visible: notificationManager.message.length > 0
                width: Math.min(islandRoot.maxWidth - 52, implicitWidth)
                text: notificationManager.message
                color: "#cbd5e1"
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }
}
