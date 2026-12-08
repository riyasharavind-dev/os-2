import QtQuick

/**
 * @brief Full-screen OS Application Launcher with responsive vertical scrolling
 * and a fixed bottom-left User Profile & Power Management section.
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

    visible: opacity > 0.01
    opacity: open ? 1.0 : 0.0
    radius: 0

    onOpenChanged: {
        if (!open) {
            userMenuOpen = false
            pendingPowerAction = ""
            powerError = ""
        }
    }

    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#EBEEF6FF" }
        GradientStop { position: 1.0; color: "#DECFDFF5" }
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

    // Header
    Item {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 36
        anchors.leftMargin: 48
        anchors.rightMargin: 48
        height: 40

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            text: "Applications"
            color: "#0f172a"
            font.pixelSize: 22
            font.weight: Font.DemiBold
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            width: 32
            height: 32
            radius: 16
            color: closeBtnMouse.containsMouse ? "#240f172a" : "#120f172a"

            Text {
                anchors.centerIn: parent
                text: "×"
                color: "#0f172a"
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

    // Empty state
    Text {
        anchors.centerIn: parent
        visible: !menuRoot.apps || menuRoot.apps.length === 0
        text: "No applications installed"
        color: "#334155"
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
        anchors.topMargin: 20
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
                        color: itemMouse.containsMouse ? "#220f172a" : "transparent"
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
                            color: "#2B0f172a"
                            visible: !modelData.iconUrl || modelData.iconUrl.length === 0

                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "A"
                                color: "#0f172a"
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
                            color: "#0f172a"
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
                            appRegistry.launchEntry(modelData)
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
        color: "#475569"
        opacity: 0.45
    }

    // Fixed bottom bar (never scrolls with the application grid)
    Item {
        id: bottomBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 68

        // Fixed bottom-left User Profile button (positioned beside LauncherButton at x=18)
        Rectangle {
            id: userProfileButton
            anchors.left: parent.left
            anchors.leftMargin: 66
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            height: 36
            width: userBtnRow.implicitWidth + 22
            radius: 18

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: menuRoot.userMenuOpen ? "#F5FFFFFF" : "#D9E8F6FF" }
                GradientStop { position: 1.0; color: menuRoot.userMenuOpen ? "#EBF2F7FC" : "#BFE0EFFC" }
            }

            border.width: 1
            border.color: menuRoot.userMenuOpen ? "#FFFFFFFF" : "#99FFFFFF"

            Row {
                id: userBtnRow
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#2563eb"

                    Text {
                        anchors.centerIn: parent
                        text: {
                            var u = shellController.activeUsername
                            return (u && u.length > 0) ? u.charAt(0).toUpperCase() : "U"
                        }
                        color: "#ffffff"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: shellController.activeUsername.length > 0
                          ? shellController.activeUsername
                          : "User"
                    color: "#0f172a"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
            }

            MouseArea {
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
