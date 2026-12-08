import QtQuick

/**
 * @brief Reusable Universal Search Bar component styled after the OS dark glass pill.
 */
Rectangle {
    id: searchRoot

    property alias text: textInput.text
    property string placeholderText: "Search"
    property bool lightStyle: false
    readonly property bool inputFocused: textInput.activeFocus

    signal escapePressed()
    signal accepted()

    function focusInput() {
        textInput.forceActiveFocus()
    }

    function clearSearch() {
        textInput.text = ""
    }

    height: lightStyle ? 30 : 36
    radius: lightStyle ? 4 : height / 2
    color: lightStyle
           ? "#ffffff"
           : (textInput.activeFocus ? "#A6282C36" : "#8020242E")
    border.width: 1
    border.color: lightStyle
                  ? (textInput.activeFocus ? "#0078d4" : "#d1d5db")
                  : (textInput.activeFocus ? "#66FFFFFF" : "#38FFFFFF")

    // Consume clicks and focus the text input
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onClicked: textInput.forceActiveFocus()
    }

    // Magnifying glass icon
    Canvas {
        id: searchIcon
        width: 14
        height: 14
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = searchRoot.lightStyle ? "#6b7280" : "#9ca3af"
            ctx.lineWidth = 1.5
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.arc(5.8, 5.8, 4.1, 0, Math.PI * 2, false)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(8.9, 8.9)
            ctx.lineTo(12.5, 12.5)
            ctx.stroke()
        }
    }

    // Input field + placeholder
    Item {
        anchors.left: searchIcon.right
        anchors.right: clearBtn.visible ? clearBtn.left : parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        clip: true

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            text: searchRoot.placeholderText
            color: searchRoot.lightStyle ? "#6b7280" : "#9ca3af"
            font.pixelSize: searchRoot.lightStyle ? 12 : 13
            font.weight: Font.Normal
            visible: textInput.text.length === 0
        }

        TextInput {
            id: textInput
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: searchRoot.lightStyle ? "#111827" : "#f8fafc"
            selectionColor: "#2563eb"
            selectedTextColor: "#ffffff"
            font.pixelSize: searchRoot.lightStyle ? 12 : 13
            font.weight: Font.Normal
            selectByMouse: true
            Keys.onEscapePressed: searchRoot.escapePressed()
            Keys.onReturnPressed: searchRoot.accepted()
            Keys.onEnterPressed: searchRoot.accepted()
        }
    }

    // Clear button when query is non-empty
    Rectangle {
        id: clearBtn
        visible: textInput.text.length > 0
        width: 18
        height: 18
        radius: 9
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        color: searchRoot.lightStyle
               ? (clearMouse.containsMouse ? "#e5e7eb" : "#f3f4f6")
               : (clearMouse.containsMouse ? "#4DFFFFFF" : "#26FFFFFF")

        Text {
            anchors.centerIn: parent
            text: "×"
            color: searchRoot.lightStyle ? "#374151" : "#f8fafc"
            font.pixelSize: 12
            font.weight: Font.Medium
        }

        MouseArea {
            id: clearMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                textInput.text = ""
                textInput.forceActiveFocus()
            }
        }
    }
}
