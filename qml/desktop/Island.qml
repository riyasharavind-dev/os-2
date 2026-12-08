import QtQuick

/**
 * @brief Always-visible top-center pure-black Island pill for centralized notifications.
 */
Rectangle {
    id: islandRoot

    property real maxWidth: 480
    readonly property bool active: notificationManager.hasNotification

    height: active ? Math.max(40, notifRow.implicitHeight + 16) : 28
    width: active
           ? Math.min(maxWidth, Math.max(240, notifRow.implicitWidth + 32))
           : 126
    radius: height / 2

    color: "#000000"
    border.width: 0

    Behavior on width {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on height {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // Active notification preview (idle state has zero text or decorations)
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

    MouseArea {
        anchors.fill: parent
        enabled: islandRoot.active
        cursorShape: islandRoot.active ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (islandRoot.active) {
                notificationManager.openNotification(notificationManager.activeId)
            }
        }
    }
}
