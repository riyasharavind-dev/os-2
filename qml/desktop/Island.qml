import QtQuick

/**
 * @brief Always-visible top-center pure-black rounded-rectangle Dynamic Island.
 */
Rectangle {
    id: islandRoot

    property real maxWidth: 480
    property bool lockedMode: false
    property bool hideSensitive: false
    property bool showPreviews: true
    readonly property bool active: notificationManager.hasNotification &&
                                   (!lockedMode || showPreviews)

    height: active ? Math.max(44, notifRow.implicitHeight + 16) : 30
    width: active
           ? Math.min(maxWidth, Math.max(250, notifRow.implicitWidth + 32))
           : 136
    radius: active ? 18 : 11

    color: "#000000"
    border.width: 0

    Behavior on width {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on height {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on radius {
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
                    visible: notificationManager.source.length > 0
                    text: "•"
                    color: "#64748b"
                    font.pixelSize: 11
                }

                Text {
                    text: (islandRoot.lockedMode && islandRoot.hideSensitive)
                          ? "Notification"
                          : notificationManager.title
                    color: "#f8fafc"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            Text {
                id: msgText
                readonly property string displayMsg: (islandRoot.lockedMode && islandRoot.hideSensitive)
                                                   ? "Content hidden while locked"
                                                   : notificationManager.message
                visible: displayMsg.length > 0
                width: Math.min(islandRoot.maxWidth - 52, implicitWidth)
                text: displayMsg
                color: "#cbd5e1"
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: islandRoot.active && !islandRoot.lockedMode
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (islandRoot.active && !islandRoot.lockedMode) {
                notificationManager.openNotification(notificationManager.activeId)
            }
        }
    }
}
