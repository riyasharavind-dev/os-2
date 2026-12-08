import QtQuick

/**
 * @brief User Profile & Power Management menu anchored at bottom-left of the Launcher.
 */
Rectangle {
    id: userMenuRoot

    property bool showAccountInfo: false

    signal closeRequested()
    signal openPowerSettingsRequested()
    signal powerConfirmRequested(string actionId, string titleText, string bodyText)

    width: 248
    height: menuCol.implicitHeight + 16
    radius: 14

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#F2F5FAFF" }
        GradientStop { position: 1.0; color: "#E6DFECFA" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: parent.radius + 1
        color: "transparent"
        border.width: 1
        border.color: "#240f172a"
        z: -1
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: menuCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 2

        // Logged-in User Header
        Rectangle {
            width: parent.width
            height: 46
            radius: 10
            color: "#120f172a"

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#2563eb"

                    Text {
                        anchors.centerIn: parent
                        text: {
                            var u = shellController.activeUsername
                            return (u && u.length > 0) ? u.charAt(0).toUpperCase() : "U"
                        }
                        color: "#ffffff"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 44

                    Text {
                        text: shellController.activeUsername.length > 0
                              ? shellController.activeUsername
                              : "Active User"
                        color: "#0f172a"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        width: parent.width
                    }

                    Text {
                        text: "Signed in"
                        color: "#64748b"
                        font.pixelSize: 11
                    }
                }
            }
        }

        // Real Account Info toggle
        Rectangle {
            width: parent.width
            height: 30
            radius: 7
            color: infoMouse.containsMouse ? "#007aff" : "transparent"

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                text: userMenuRoot.showAccountInfo ? "Hide Account Info" : "Account Info"
                color: infoMouse.containsMouse ? "#ffffff" : "#0f172a"
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            MouseArea {
                id: infoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: userMenuRoot.showAccountInfo = !userMenuRoot.showAccountInfo
            }
        }

        Rectangle {
            visible: userMenuRoot.showAccountInfo
            width: parent.width
            height: accountDetailsText.implicitHeight + 14
            radius: 8
            color: "#140f172a"

            Text {
                id: accountDetailsText
                anchors.fill: parent
                anchors.margins: 7
                text: shellController.userAccountDetails()
                color: "#334155"
                font.pixelSize: 11
                lineHeight: 1.3
                wrapMode: Text.WordWrap
            }
        }

        // Unavailable actions (honestly marked)
        Repeater {
            model: ["Manage Accounts"]

            Rectangle {
                width: menuCol.width
                height: 28
                radius: 7
                color: "transparent"

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: modelData
                    color: "#94a3b8"
                    font.pixelSize: 12
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    text: "Unavailable"
                    color: "#94a3b8"
                    font.pixelSize: 10
                }
            }
        }

        // Lock Screen
        Rectangle {
            width: parent.width
            height: 30
            radius: 7
            color: lockMouse.containsMouse ? "#007aff" : "transparent"

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                text: "Lock Screen"
                color: lockMouse.containsMouse ? "#ffffff" : "#0f172a"
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            MouseArea {
                id: lockMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    userMenuRoot.closeRequested()
                    shellController.lockScreen()
                }
            }
        }

        // Switch User
        Rectangle {
            width: parent.width
            height: 30
            radius: 7
            color: switchMouse.containsMouse ? "#007aff" : "transparent"

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                text: "Switch User"
                color: switchMouse.containsMouse ? "#ffffff" : "#0f172a"
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            MouseArea {
                id: switchMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    userMenuRoot.closeRequested()
                    shellController.logout()
                }
            }
        }

        // Sign Out
        Rectangle {
            width: parent.width
            height: 30
            radius: 7
            color: signOutMouse.containsMouse ? "#007aff" : "transparent"

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                text: "Sign Out"
                color: signOutMouse.containsMouse ? "#ffffff" : "#0f172a"
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            MouseArea {
                id: signOutMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    userMenuRoot.closeRequested()
                    shellController.logout()
                }
            }
        }

        Rectangle {
            width: parent.width - 12
            height: 1
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#1F0f172a"
        }

        // Power Settings
        Rectangle {
            width: parent.width
            height: 30
            radius: 7
            color: pwrSetMouse.containsMouse ? "#007aff" : "transparent"

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                text: "Power Settings..."
                color: pwrSetMouse.containsMouse ? "#ffffff" : "#0f172a"
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            MouseArea {
                id: pwrSetMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    userMenuRoot.closeRequested()
                    userMenuRoot.openPowerSettingsRequested()
                }
            }
        }

        Rectangle {
            width: parent.width - 12
            height: 1
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#1F0f172a"
        }

        // Sleep, Restart, Shut Down
        Repeater {
            model: [
                { id: "suspend",  label: "Sleep",        title: "Put System to Sleep?", body: "The system will suspend to low-power sleep." },
                { id: "reboot",   label: "Restart...",   title: "Restart System?",      body: "Are you sure you want to restart the computer now?" },
                { id: "poweroff", label: "Shut Down...", title: "Shut Down System?",    body: "Are you sure you want to shut down the computer now?" }
            ]

            Rectangle {
                width: menuCol.width
                height: 30
                radius: 7
                color: pwrMouse.containsMouse ? (modelData.id === "poweroff" ? "#dc2626" : "#007aff") : "transparent"

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: modelData.label
                    color: pwrMouse.containsMouse ? "#ffffff" : "#0f172a"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: pwrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        userMenuRoot.closeRequested()
                        userMenuRoot.powerConfirmRequested(modelData.id, modelData.title, modelData.body)
                    }
                }
            }
        }
    }
}
