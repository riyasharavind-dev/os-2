import QtQuick

/**
 * @brief Reusable native application window container for the OS desktop.
 *
 * Supports titlebar dragging, edge/corner resizing, minimize, maximize/restore,
 * close, and click-to-focus activation.
 */
Item {
    id: screenRoot

    property string windowTitle: "Window"
    property bool active: true
    property bool minimized: false
    property bool maximized: false

    property int minWidth: 360
    property int minHeight: 240

    // Saved geometry for restore after maximize
    property real restoreX: 120
    property real restoreY: 80
    property real restoreWidth: 640
    property real restoreHeight: 420

    default property alias contentData: contentArea.data

    signal activated()
    signal closeRequested()
    signal minimizeRequested()

    width: 640
    height: 420
    visible: !minimized

    function toggleMaximize() {
        if (!parent) {
            return
        }
        if (!maximized) {
            restoreX = x
            restoreY = y
            restoreWidth = width
            restoreHeight = height
            x = 0
            y = 0
            width = parent.width
            height = parent.height
            maximized = true
        } else {
            x = restoreX
            y = restoreY
            width = restoreWidth
            height = restoreHeight
            maximized = false
        }
    }

    // Subtle outer shadow border
    Rectangle {
        anchors.fill: windowFrame
        anchors.margins: -1
        radius: screenRoot.maximized ? 0 : 15
        color: "transparent"
        border.width: 1
        border.color: screenRoot.active ? "#380f172a" : "#1F0f172a"
    }

    Rectangle {
        id: windowFrame
        anchors.fill: parent
        radius: screenRoot.maximized ? 0 : 14
        color: "#ffffff"
        clip: true

        // Click anywhere on window to activate/focus
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            propagateComposedEvents: true
            onPressed: function(mouse) {
                screenRoot.activated()
                mouse.accepted = false
            }
        }

        // Titlebar
        Rectangle {
            id: titleBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 40
            color: "#f8fafc"

            // Dragging area
            MouseArea {
                id: dragArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                property point startMousePos
                property real startX
                property real startY

                onPressed: function(mouse) {
                    screenRoot.activated()
                    if (screenRoot.maximized) {
                        return
                    }
                    startMousePos = mapToItem(screenRoot.parent, mouse.x, mouse.y)
                    startX = screenRoot.x
                    startY = screenRoot.y
                }

                onPositionChanged: function(mouse) {
                    if (!pressed || screenRoot.maximized || !screenRoot.parent) {
                        return
                    }
                    var cur = mapToItem(screenRoot.parent, mouse.x, mouse.y)
                    var nextX = startX + (cur.x - startMousePos.x)
                    var nextY = startY + (cur.y - startMousePos.y)
                    var maxX = Math.max(0, screenRoot.parent.width - 80)
                    var maxY = Math.max(0, screenRoot.parent.height - 40)
                    screenRoot.x = Math.max(-screenRoot.width + 80, Math.min(nextX, maxX))
                    screenRoot.y = Math.max(0, Math.min(nextY, maxY))
                }

                onDoubleClicked: screenRoot.toggleMaximize()
            }

            // Traffic-light window controls (Close, Minimize, Maximize)
            Row {
                id: controlsRow
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                // Close
                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    color: screenRoot.active
                           ? (closeMouse.containsMouse ? "#e0483e" : "#ff5f57")
                           : "#cbd5e1"
                    border.width: 0.5
                    border.color: "#22000000"

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: screenRoot.closeRequested()
                    }
                }

                // Minimize
                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    color: screenRoot.active
                           ? (minMouse.containsMouse ? "#e09e1a" : "#febc2e")
                           : "#cbd5e1"
                    border.width: 0.5
                    border.color: "#22000000"

                    MouseArea {
                        id: minMouse
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            screenRoot.minimized = true
                            screenRoot.minimizeRequested()
                        }
                    }
                }

                // Maximize / Restore
                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    color: screenRoot.active
                           ? (maxMouse.containsMouse ? "#1aab31" : "#28c840")
                           : "#cbd5e1"
                    border.width: 0.5
                    border.color: "#22000000"

                    MouseArea {
                        id: maxMouse
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: screenRoot.toggleMaximize()
                    }
                }
            }

            // Centered window title
            Text {
                anchors.centerIn: parent
                text: screenRoot.windowTitle
                color: screenRoot.active ? "#0f172a" : "#64748b"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                width: Math.max(80, parent.width - 160)
                horizontalAlignment: Text.AlignHCenter
            }

            // Bottom divider
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: "#e2e8f0"
            }
        }

        // Application content area
        Item {
            id: contentArea
            anchors.top: titleBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
        }
    }

    // Resize handle: Right edge
    MouseArea {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.topMargin: 40
        anchors.bottomMargin: 10
        width: 6
        enabled: !screenRoot.maximized
        cursorShape: Qt.SizeHorCursor
        property point startPos
        property real startW

        onPressed: function(mouse) {
            screenRoot.activated()
            startPos = mapToItem(screenRoot.parent, mouse.x, mouse.y)
            startW = screenRoot.width
        }
        onPositionChanged: function(mouse) {
            if (!pressed || !screenRoot.parent) return
            var cur = mapToItem(screenRoot.parent, mouse.x, mouse.y)
            var nextW = startW + (cur.x - startPos.x)
            var maxW = screenRoot.parent.width - screenRoot.x
            screenRoot.width = Math.max(screenRoot.minWidth, Math.min(nextW, maxW))
        }
    }

    // Resize handle: Bottom edge
    MouseArea {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        height: 6
        enabled: !screenRoot.maximized
        cursorShape: Qt.SizeVerCursor
        property point startPos
        property real startH

        onPressed: function(mouse) {
            screenRoot.activated()
            startPos = mapToItem(screenRoot.parent, mouse.x, mouse.y)
            startH = screenRoot.height
        }
        onPositionChanged: function(mouse) {
            if (!pressed || !screenRoot.parent) return
            var cur = mapToItem(screenRoot.parent, mouse.x, mouse.y)
            var nextH = startH + (cur.y - startPos.y)
            var maxH = screenRoot.parent.height - screenRoot.y
            screenRoot.height = Math.max(screenRoot.minHeight, Math.min(nextH, maxH))
        }
    }

    // Resize handle: Bottom-right corner
    MouseArea {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 14
        height: 14
        enabled: !screenRoot.maximized
        cursorShape: Qt.SizeFDiagCursor
        property point startPos
        property real startW
        property real startH

        onPressed: function(mouse) {
            screenRoot.activated()
            startPos = mapToItem(screenRoot.parent, mouse.x, mouse.y)
            startW = screenRoot.width
            startH = screenRoot.height
        }
        onPositionChanged: function(mouse) {
            if (!pressed || !screenRoot.parent) return
            var cur = mapToItem(screenRoot.parent, mouse.x, mouse.y)
            var nextW = startW + (cur.x - startPos.x)
            var nextH = startH + (cur.y - startPos.y)
            var maxW = screenRoot.parent.width - screenRoot.x
            var maxH = screenRoot.parent.height - screenRoot.y
            screenRoot.width = Math.max(screenRoot.minWidth, Math.min(nextW, maxW))
            screenRoot.height = Math.max(screenRoot.minHeight, Math.min(nextH, maxH))
        }
    }
}
