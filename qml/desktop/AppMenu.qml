import QtQuick
import "../components"

/**
 * @brief Full-screen OS Application Launcher with dark translucent backdrop,
 * top-left Search Bar, vertically scrollable grid, and fixed bottom-left User Menu.
 */
Rectangle {
    id: menuRoot

    property bool open: false
    property var apps: []
    property bool userMenuOpen: false
    property string pendingPowerAction: ""
    property string pendingPowerTitle: ""
    property string pendingPowerBody: ""
    property string powerError: ""

    signal closeRequested()
    signal openPowerSettingsRequested()

    function clearSearch() {
        searchBar.clearSearch()
        searchService.clear()
    }

    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0
    radius: 0

    onOpenChanged: {
        if (!open) {
            userMenuOpen = false
            pendingPowerAction = ""
            powerError = ""
            searchBar.clearSearch()
            searchService.clear()
        }
    }

    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // Dark translucent frosted backdrop matching reference image
    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#CC090C12" }
        GradientStop { position: 1.0; color: "#D90D111A" }
    }

    // Clicking empty background closes user menu or launcher
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (menuRoot.pendingPowerAction.length > 0) {
                return
            }
            if (menuRoot.userMenuOpen) {
                menuRoot.userMenuOpen = false
            } else {
                menuRoot.closeRequested()
            }
        }
    }

    // Fixed Header with Top-Left Universal Search Bar
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 28
        anchors.leftMargin: 48
        anchors.rightMargin: 48
        height: 40

        SearchBar {
            id: searchBar
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(340, Math.max(220, parent.width * 0.28))
            placeholderText: "Search"
            onTextChanged: searchService.query = text
            onEscapePressed: {
                if (searchBar.text.length > 0) {
                    searchBar.clearSearch()
                } else if (menuRoot.userMenuOpen) {
                    menuRoot.userMenuOpen = false
                } else {
                    menuRoot.closeRequested()
                }
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            width: 32
            height: 32
            radius: 16
            color: closeBtnMouse.containsMouse ? "#33FFFFFF" : "#1AFFFFFF"

            Text {
                anchors.centerIn: parent
                text: "×"
                color: "#f8fafc"
                font.pixelSize: 18
                font.weight: Font.Medium
            }

            MouseArea {
                id: closeBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: menuRoot.closeRequested()
            }
        }
    }

    // Empty state (no apps or no search matches)
    Text {
        anchors.centerIn: parent
        visible: !menuRoot.apps || menuRoot.apps.length === 0
        text: searchBar.text.trim().length > 0
              ? "No matching applications"
              : "No applications installed"
        color: "#cbd5e1"
        font.pixelSize: 15
        font.weight: Font.Medium
    }

    // Vertically scrollable responsive application grid
    Flickable {
        id: gridArea
        anchors.top: headerBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: bottomBar.top
        anchors.topMargin: 24
        anchors.leftMargin: 48
        anchors.rightMargin: 48
        anchors.bottomMargin: 12
        contentWidth: width
        contentHeight: appGrid.implicitHeight + 16
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        visible: menuRoot.apps && menuRoot.apps.length > 0

        readonly property int targetCellWidth: 136
        readonly property int colGap: 24
        readonly property int cols: Math.max(4, Math.floor((width + colGap) / (targetCellWidth + colGap)))

        Grid {
            id: appGrid
            width: parent.width
            columns: gridArea.cols
            columnSpacing: gridArea.colGap
            rowSpacing: 26

            Repeater {
                model: menuRoot.apps

                Item {
                    width: (appGrid.width - (appGrid.columns - 1) * appGrid.columnSpacing) / appGrid.columns
                    height: 114

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: itemMouse.containsMouse ? "#24FFFFFF" : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 12
                        spacing: 10

                        // Fallback monogram tile for apps without a raster icon
                        Rectangle {
                            width: 64
                            height: 64
                            radius: 16
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#2EFFFFFF"
                            visible: !modelData.iconUrl || modelData.iconUrl.length === 0

                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "A"
                                color: "#f8fafc"
                                font.pixelSize: 24
                                font.weight: Font.DemiBold
                            }
                        }

                        // Discovered application icon
                        Image {
                            width: 64
                            height: 64
                            anchors.horizontalCenter: parent.horizontalCenter
                            source: modelData.iconUrl ? modelData.iconUrl : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: modelData.iconUrl && modelData.iconUrl.length > 0
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: modelData.name ? modelData.name : ""
                            color: "#f8fafc"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menuRoot.userMenuOpen = false
                            var isSettings = modelData.internalId === "settings" ||
                                             modelData.name === "Settings"
                            if (isSettings) {
                                console.info("[Settings] App Menu item clicked")
                            }
                            var accepted = appRegistry.launchEntry(modelData)
                            if (isSettings) {
                                console.info("[Settings] AppRegistry launch request accepted:", accepted)
                            }
                            menuRoot.closeRequested()
                        }
                    }
                }
            }
        }
    }

    // Subtle scrollbar indicator when content overflows
    Rectangle {
        visible: gridArea.visible && gridArea.contentHeight > gridArea.height
        anchors.right: gridArea.right
        anchors.rightMargin: -12
        y: gridArea.y + (gridArea.contentY / Math.max(1, gridArea.contentHeight)) * gridArea.height
        width: 4
        height: Math.max(28, (gridArea.height / Math.max(1, gridArea.contentHeight)) * gridArea.height)
        radius: 2
        color: "#cbd5e1"
        opacity: 0.45
    }

    // Fixed bottom bar (never scrolls with the application grid)
    Item {
        id: bottomBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 68

        // Fixed bottom-left icon-only User Profile button
        Rectangle {
            id: userProfileButton
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            width: 36
            height: 36
            radius: 18

            color: menuRoot.userMenuOpen ? "#4DFFFFFF" : "#29FFFFFF"
            border.width: 1
            border.color: menuRoot.userMenuOpen ? "#99FFFFFF" : "#40FFFFFF"

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: userBtnMouse.containsMouse ? "#1FFFFFFF" : "transparent"
            }

            Canvas {
                width: 18
                height: 18
                anchors.centerIn: parent
                antialiasing: true

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    ctx.strokeStyle = "#f8fafc"
                    ctx.fillStyle = "#f8fafc"
                    ctx.lineWidth = 1.65

                    // Outer circle
                    ctx.beginPath()
                    ctx.arc(9, 9, 7.2, 0, Math.PI * 2, false)
                    ctx.stroke()

                    // Head
                    ctx.beginPath()
                    ctx.arc(9, 6.7, 2.2, 0, Math.PI * 2, false)
                    ctx.fill()

                    // Shoulders
                    ctx.beginPath()
                    ctx.arc(9, 14.2, 4.5, Math.PI * 1.18, Math.PI * 1.82, false)
                    ctx.fill()
                }
            }

            MouseArea {
                id: userBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: menuRoot.userMenuOpen = !menuRoot.userMenuOpen
            }
        }
    }

    // User Profile & Power Menu anchored above bottom-left User Profile button
    UserMenu {
        id: userMenu
        z: 960
        visible: menuRoot.userMenuOpen
        anchors.left: bottomBar.left
        anchors.leftMargin: 18
        anchors.bottom: bottomBar.top
        anchors.bottomMargin: 4
        onCloseRequested: menuRoot.userMenuOpen = false
        onOpenPowerSettingsRequested: {
            menuRoot.closeRequested()
            menuRoot.openPowerSettingsRequested()
        }
        onPowerConfirmRequested: function(actionId, titleText, bodyText) {
            menuRoot.powerError = ""
            menuRoot.pendingPowerAction = actionId
            menuRoot.pendingPowerTitle = titleText
            menuRoot.pendingPowerBody = bodyText
        }
    }

    // Explicit Power Confirmation Dialog (Restart / Shut Down / Sleep)
    Rectangle {
        visible: menuRoot.pendingPowerAction.length > 0
        anchors.fill: parent
        color: "#660f172a"
        z: 980

        MouseArea {
            anchors.fill: parent
        }

        Rectangle {
            anchors.centerIn: parent
            width: 340
            height: confirmCol.implicitHeight + 36
            radius: 16
            color: "#f8fafc"
            border.width: 1
            border.color: "#cbd5e1"

            Column {
                id: confirmCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 12

                Text {
                    text: menuRoot.pendingPowerTitle
                    color: "#0f172a"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }

                Text {
                    width: parent.width
                    text: menuRoot.pendingPowerBody
                    color: "#475569"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }

                Text {
                    visible: menuRoot.powerError.length > 0
                    width: parent.width
                    text: menuRoot.powerError
                    color: "#dc2626"
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }

                Row {
                    anchors.right: parent.right
                    spacing: 10

                    Rectangle {
                        width: 82
                        height: 32
                        radius: 8
                        color: cancelMouse.containsMouse ? "#e2e8f0" : "#f1f5f9"
                        border.width: 1
                        border.color: "#cbd5e1"

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: "#334155"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                menuRoot.pendingPowerAction = ""
                                menuRoot.powerError = ""
                            }
                        }
                    }

                    Rectangle {
                        width: 94
                        height: 32
                        radius: 8
                        color: menuRoot.pendingPowerAction === "poweroff"
                               ? (okMouse.containsMouse ? "#b91c1c" : "#dc2626")
                               : (okMouse.containsMouse ? "#0066d6" : "#007aff")

                        Text {
                            anchors.centerIn: parent
                            text: "Confirm"
                            color: "#ffffff"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: okMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var err = shellController.executePowerAction(menuRoot.pendingPowerAction)
                                if (err && err.length > 0) {
                                    menuRoot.powerError = err
                                } else {
                                    menuRoot.pendingPowerAction = ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
