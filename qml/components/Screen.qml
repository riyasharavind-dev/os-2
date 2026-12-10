import QtQuick
import QtQuick.Controls

/**
 * @brief Reusable native application window container styled after Windows 11.
 *
 * Supports titlebar dragging, edge/corner resizing, minimize, maximize/restore,
 * close, and click-to-focus activation.
 */
Item {
    id: screenRoot

    property string windowTitle: "Window"
    property string windowIconUrl: ""
    property bool active: true
    property bool minimized: false
    property bool maximized: false
    property bool pinned: false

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
        radius: screenRoot.maximized ? 0 : 9
        color: "transparent"
        border.width: 1
        border.color: screenRoot.active ? "#30000000" : "#1A000000"
    }

    Rectangle {
        id: windowFrame
        anchors.fill: parent
        radius: screenRoot.maximized ? 0 : 8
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

        // Windows 11 Titlebar (left-aligned title + right-aligned Min/Max/Close)
        Rectangle {
            id: titleBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 34
            color: screenRoot.active ? "#f3f3f3" : "#f9fafb"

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
                    var maxY = Math.max(0, screenRoot.parent.height - 34)
                    screenRoot.x = Math.max(-screenRoot.width + 80, Math.min(nextX, maxX))
                    screenRoot.y = Math.max(0, Math.min(nextY, maxY))
                }

                onDoubleClicked: screenRoot.toggleMaximize()
            }

            // Left-aligned icon + window title
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: controlsRow.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Image {
                    visible: screenRoot.windowIconUrl.length > 0
                    width: 16
                    height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    source: screenRoot.windowIconUrl
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: screenRoot.windowTitle
                    color: screenRoot.active ? "#111827" : "#6b7280"
                    font.pixelSize: 12
                    font.weight: Font.Normal
                    elide: Text.ElideRight
                    width: Math.max(60, parent.width - (screenRoot.windowIconUrl.length > 0 ? 24 : 0))
                }
            }

            // Right-aligned caption controls (Minimize, Maximize/Restore, Pin, Close)
            Row {
                id: controlsRow
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                spacing: 0

                // Minimize
                Rectangle {
                    width: 44
                    height: parent.height
                    color: minMouse.containsMouse ? "#e5e7eb" : "transparent"

                    Rectangle {
                        width: 10
                        height: 1
                        anchors.centerIn: parent
                        color: screenRoot.active ? "#111827" : "#6b7280"
                    }

                    MouseArea {
                        id: minMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !screenRoot.pinned
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            screenRoot.minimized = true
                            screenRoot.minimizeRequested()
                        }
                    }
                }

                // Maximize / Restore
                Rectangle {
                    width: 44
                    height: parent.height
                    color: maxMouse.containsMouse ? "#e5e7eb" : "transparent"

                    Item {
                        width: 10
                        height: 10
                        anchors.centerIn: parent

                        Rectangle {
                            visible: !screenRoot.maximized
                            anchors.fill: parent
                            color: "transparent"
                            border.width: 1
                            border.color: screenRoot.active ? "#111827" : "#6b7280"
                        }

                        // Restore double-square icon when maximized
                        Item {
                            visible: screenRoot.maximized
                            anchors.fill: parent
                            Rectangle {
                                x: 2; y: 0; width: 8; height: 8
                                color: "transparent"
                                border.width: 1
                                border.color: screenRoot.active ? "#111827" : "#6b7280"
                            }
                            Rectangle {
                                x: 0; y: 2; width: 8; height: 8
                                color: titleBar.color
                                border.width: 1
                                border.color: screenRoot.active ? "#111827" : "#6b7280"
                            }
                        }
                    }

                    MouseArea {
                        id: maxMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: screenRoot.toggleMaximize()
                    }
                }

                // Pin / Unpin (always on top within the application window layer)
                Rectangle {
                    width: 42
                    height: parent.height
                    color: screenRoot.pinned ? "#dbeafe" : (pinMouse.containsMouse ? "#e5e7eb" : "transparent")

                    Canvas {
                        id: pinIcon
                        width: 14
                        height: 14
                        anchors.centerIn: parent
                        antialiasing: true
                        property bool hovered: pinMouse.containsMouse
                        property bool isPinned: screenRoot.pinned
                        property bool winActive: screenRoot.active
                        onHoveredChanged: requestPaint()
                        onIsPinnedChanged: requestPaint()
                        onWinActiveChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            ctx.strokeStyle = isPinned ? "#1d4ed8" : (hovered || winActive ? "#111827" : "#6b7280")
                            ctx.fillStyle = ctx.strokeStyle
                            ctx.lineWidth = 1.4
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            ctx.beginPath()
                            ctx.moveTo(4, 1.5); ctx.lineTo(10, 1.5)
                            ctx.lineTo(9, 5); ctx.lineTo(10.5, 7)
                            ctx.lineTo(3.5, 7); ctx.lineTo(5, 5)
                            ctx.closePath()
                            ctx.fill()
                            ctx.beginPath()
                            ctx.moveTo(7, 7); ctx.lineTo(7, 12.5)
                            ctx.moveTo(7, 12.5); ctx.lineTo(5.5, 11)
                            ctx.stroke()
                        }
                    }

                    ToolTip.visible: pinMouse.containsMouse
                    ToolTip.text: screenRoot.pinned ? "Unpin Window" : "Pin Window"
                    ToolTip.delay: 500

                    MouseArea {
                        id: pinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            screenRoot.activated()
                            screenRoot.pinned = !screenRoot.pinned
                        }
                    }
                }

                // Close
                Rectangle {
                    width: 46
                    height: parent.height
                    color: closeMouse.containsMouse ? "#c42b1c" : "transparent"

                    Canvas {
                        width: 10
                        height: 10
                        anchors.centerIn: parent
                        antialiasing: true
                        property bool hovered: closeMouse.containsMouse
                        property bool winActive: screenRoot.active
                        onHoveredChanged: requestPaint()
                        onWinActiveChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.reset()
                            ctx.strokeStyle = hovered ? "#ffffff" : (winActive ? "#111827" : "#6b7280")
                            ctx.lineWidth = 1.2
                            ctx.beginPath()
                            ctx.moveTo(1, 1); ctx.lineTo(9, 9)
                            ctx.moveTo(9, 1); ctx.lineTo(1, 9)
                            ctx.stroke()
                        }
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: screenRoot.closeRequested()
                    }
                }
            }

            // Bottom hairline divider
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: "#e5e7eb"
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
        anchors.topMargin: 34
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
