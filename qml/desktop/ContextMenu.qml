import QtQuick

/**
 * @brief Desktop right-click context menu matching the OS glass aesthetic.
 */
Item {
    id: menuRoot

    property string viewMode: "medium"
    property string sortMode: "name"
    property string openSubmenuId: ""
    property real submenuY: 0

    signal actionTriggered(string actionId)
    signal closeRequested()

    width: mainPanel.width
    height: mainPanel.height

    onVisibleChanged: {
        if (!visible) {
            openSubmenuId = ""
        }
    }

    function activeSubmenuItems() {
        if (openSubmenuId === "view") {
            return [
                { id: "view_large",  label: "Large Icons",  checked: menuRoot.viewMode === "large" },
                { id: "view_medium", label: "Medium Icons", checked: menuRoot.viewMode === "medium" },
                { id: "view_small",  label: "Small Icons",  checked: menuRoot.viewMode === "small" }
            ]
        }
        if (openSubmenuId === "sort") {
            return [
                { id: "sort_name", label: "Name",          checked: menuRoot.sortMode === "name" },
                { id: "sort_type", label: "Type",          checked: menuRoot.sortMode === "type" },
                { id: "sort_date", label: "Date Modified", checked: menuRoot.sortMode === "date" }
            ]
        }
        if (openSubmenuId === "new") {
            return [
                { id: "new_folder",    label: "Folder",    checked: false },
                { id: "new_text_file", label: "Text File", checked: false }
            ]
        }
        return []
    }

    readonly property var menuItems: [
        { id: "view",             label: "View",               hasSubmenu: true,  divider: false },
        { id: "sort",             label: "Sort By",            hasSubmenu: true,  divider: false },
        { id: "refresh",          label: "Refresh",            hasSubmenu: false, divider: true  },
        { id: "new",              label: "New",                hasSubmenu: true,  divider: true  },
        { id: "display_settings", label: "Display Settings",   hasSubmenu: false, divider: false },
        { id: "personalize",      label: "Personalize",        hasSubmenu: false, divider: true  },
        { id: "terminal",         label: "Terminal",           hasSubmenu: false, divider: false },
        { id: "system_info",      label: "System Information", hasSubmenu: false, divider: false }
    ]

    Rectangle {
        id: mainPanel
        width: 196
        height: menuCol.implicitHeight + 12
        radius: 12

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: "#EEF5FAFF" }
            GradientStop { position: 1.0; color: "#E0E6F2FC" }
        }

        border.width: 1
        border.color: "#B3FFFFFF"

        // Consume clicks inside menu
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: menuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 2

            Repeater {
                model: menuRoot.menuItems

                Column {
                    id: itemRowWrapper
                    width: menuCol.width
                    spacing: 4

                    Rectangle {
                        id: itemRect
                        width: parent.width
                        height: 30
                        radius: 7
                        readonly property bool highlighted: itemMouse.containsMouse ||
                            (modelData.hasSubmenu && menuRoot.openSubmenuId === modelData.id)
                        color: highlighted ? "#007aff" : "transparent"

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: modelData.label
                            color: itemRect.highlighted ? "#ffffff" : "#0f172a"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Text {
                            visible: modelData.hasSubmenu
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            text: ">"
                            color: itemRect.highlighted ? "#ffffff" : "#64748b"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                if (modelData.hasSubmenu) {
                                    menuRoot.submenuY = itemRowWrapper.y + 6
                                    menuRoot.openSubmenuId = modelData.id
                                } else {
                                    menuRoot.openSubmenuId = ""
                                }
                            }
                            onClicked: {
                                if (modelData.hasSubmenu) {
                                    menuRoot.submenuY = itemRowWrapper.y + 6
                                    menuRoot.openSubmenuId =
                                        (menuRoot.openSubmenuId === modelData.id) ? "" : modelData.id
                                } else {
                                    menuRoot.actionTriggered(modelData.id)
                                    menuRoot.closeRequested()
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: modelData.divider
                        width: parent.width - 16
                        height: 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: "#1F0f172a"
                    }
                }
            }
        }
    }

    // Submenu panel matching the exact same glass appearance
    Rectangle {
        id: submenuPanel
        visible: menuRoot.openSubmenuId.length > 0
        width: 168
        height: submenuCol.implicitHeight + 12
        radius: 12

        x: {
            if (!menuRoot.parent) {
                return mainPanel.width + 4
            }
            var rightX = mainPanel.width + 4
            if (menuRoot.x + rightX + width > menuRoot.parent.width - 8) {
                return -width - 4
            }
            return rightX
        }
        y: {
            if (!menuRoot.parent) {
                return menuRoot.submenuY
            }
            var maxY = menuRoot.parent.height - menuRoot.y - height - 8
            return Math.max(-menuRoot.y + 8, Math.min(menuRoot.submenuY, maxY))
        }

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: "#EEF5FAFF" }
            GradientStop { position: 1.0; color: "#E0E6F2FC" }
        }

        border.width: 1
        border.color: "#B3FFFFFF"

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: submenuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 2

            Repeater {
                model: menuRoot.activeSubmenuItems()

                Rectangle {
                    width: submenuCol.width
                    height: 30
                    radius: 7
                    color: subMouse.containsMouse ? "#007aff" : "transparent"

                    Text {
                        visible: modelData.checked
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: "✓"
                        color: subMouse.containsMouse ? "#ffffff" : "#0f172a"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 28
                        text: modelData.label
                        color: subMouse.containsMouse ? "#ffffff" : "#0f172a"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: subMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menuRoot.actionTriggered(modelData.id)
                            menuRoot.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
