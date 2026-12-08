import QtQuick
import QtQuick.Controls

Rectangle {
    id: loginRoot
    anchors.fill: parent
    color: "#0b0f17"

    property bool showPassword: false
    property bool manualUserEntry: userAccounts.accounts.length === 0
    property string selectedUsername: userAccounts.accounts.length > 0
                                    ? userAccounts.accounts[0].username
                                    : ""
    property string selectedDisplayName: userAccounts.accounts.length > 0
                                       ? userAccounts.accounts[0].displayName
                                       : ""
    property string selectedAvatarUrl: userAccounts.accounts.length > 0
                                     ? userAccounts.accounts[0].avatarUrl
                                     : ""

    // Subtle atmospheric backdrop
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b101b" }
            GradientStop { position: 0.55; color: "#131c2e" }
            GradientStop { position: 1.0; color: "#0b0f17" }
        }
    }

    // Subtle shake animation on authentication error
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: loginCard; property: "xOffset"; to: -10; duration: 55 }
        NumberAnimation { target: loginCard; property: "xOffset"; to: 10; duration: 55 }
        NumberAnimation { target: loginCard; property: "xOffset"; to: -6; duration: 55 }
        NumberAnimation { target: loginCard; property: "xOffset"; to: 6; duration: 55 }
        NumberAnimation { target: loginCard; property: "xOffset"; to: 0; duration: 55 }
    }

    Connections {
        target: shellController
        function onAuthErrorChanged() {
            if (shellController.authError.length > 0) {
                passwordField.text = ""
                passwordField.forceActiveFocus()
                shakeAnim.start()
            }
        }
    }

    function submitLogin() {
        var user = manualUserEntry ? usernameField.text : selectedUsername
        shellController.attemptLogin(user, passwordField.text)
    }

    Item {
        id: loginCard
        width: 340
        height: contentCol.implicitHeight
        anchors.centerIn: parent

        property real xOffset: 0
        transform: Translate { x: loginCard.xOffset }

        opacity: 0.0
        Component.onCompleted: {
            fadeIn.start()
            if (manualUserEntry) {
                usernameField.forceActiveFocus()
            } else {
                passwordField.forceActiveFocus()
            }
        }
        NumberAnimation on opacity {
            id: fadeIn
            from: 0.0
            to: 1.0
            duration: 320
            easing.type: Easing.OutCubic
        }

        Column {
            id: contentCol
            width: parent.width
            spacing: 16

            // Centered user avatar
            Rectangle {
                id: avatarCircle
                width: 88
                height: 88
                radius: 44
                anchors.horizontalCenter: parent.horizontalCenter
                color: "#1e293b"
                border.width: 1
                border.color: "#475569"
                clip: true

                Image {
                    anchors.fill: parent
                    source: (!loginRoot.manualUserEntry && loginRoot.selectedAvatarUrl)
                            ? loginRoot.selectedAvatarUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: !loginRoot.manualUserEntry &&
                             loginRoot.selectedAvatarUrl &&
                             loginRoot.selectedAvatarUrl.length > 0
                }

                Text {
                    anchors.centerIn: parent
                    visible: loginRoot.manualUserEntry ||
                             !loginRoot.selectedAvatarUrl ||
                             loginRoot.selectedAvatarUrl.length === 0
                    text: {
                        var u = loginRoot.manualUserEntry
                                ? usernameField.text.trim()
                                : loginRoot.selectedDisplayName
                        return u.length > 0 ? u.charAt(0).toUpperCase() : "?"
                    }
                    color: "#f1f5f9"
                    font.pixelSize: 34
                    font.weight: Font.Medium
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    if (!loginRoot.manualUserEntry && loginRoot.selectedDisplayName.length > 0) {
                        return loginRoot.selectedDisplayName
                    }
                    return usernameField.text.trim().length > 0
                           ? usernameField.text.trim()
                           : "Sign In"
                }
                color: "#f8fafc"
                font.pixelSize: 22
                font.weight: Font.Medium
            }

            // Username input (shown only when manual entry is toggled or no eligible users found)
            TextField {
                id: usernameField
                visible: loginRoot.manualUserEntry
                width: parent.width
                height: 44
                placeholderText: "Username"
                placeholderTextColor: "#64748b"
                color: "#f8fafc"
                font.pixelSize: 15
                leftPadding: 14
                rightPadding: 14
                selectByMouse: true
                enabled: !shellController.authenticating
                onTextChanged: shellController.clearAuthError()
                Keys.onReturnPressed: passwordField.forceActiveFocus()
                Keys.onEnterPressed: passwordField.forceActiveFocus()

                background: Rectangle {
                    radius: 10
                    color: "#162032"
                    border.width: 1
                    border.color: usernameField.activeFocus ? "#60a5fa" : "#2b3a55"
                }
            }

            // Password input + visibility toggle
            Item {
                width: parent.width
                height: 44

                TextField {
                    id: passwordField
                    anchors.fill: parent
                    placeholderText: "Password"
                    placeholderTextColor: "#64748b"
                    color: "#f8fafc"
                    font.pixelSize: 15
                    leftPadding: 14
                    rightPadding: 64
                    echoMode: loginRoot.showPassword ? TextInput.Normal : TextInput.Password
                    selectByMouse: true
                    enabled: !shellController.authenticating
                    onTextChanged: shellController.clearAuthError()
                    Keys.onReturnPressed: loginRoot.submitLogin()
                    Keys.onEnterPressed: loginRoot.submitLogin()

                    background: Rectangle {
                        radius: 10
                        color: "#162032"
                        border.width: 1
                        border.color: passwordField.activeFocus ? "#60a5fa" : "#2b3a55"
                    }
                }

                Rectangle {
                    id: toggleBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    height: 28
                    radius: 6
                    color: toggleMouse.containsMouse ? "#263652" : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: loginRoot.showPassword ? "Hide" : "Show"
                        color: "#94a3b8"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: toggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: loginRoot.showPassword = !loginRoot.showPassword
                    }
                }
            }

            // Login button
            Rectangle {
                id: loginButton
                width: parent.width
                height: 44
                radius: 10
                color: shellController.authenticating
                       ? "#334155"
                       : (loginMouse.pressed ? "#2563eb"
                          : (loginMouse.containsMouse ? "#3b82f6" : "#2f6fed"))

                Text {
                    anchors.centerIn: parent
                    text: shellController.authenticating ? "Signing in..." : "Sign In"
                    color: "#ffffff"
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !shellController.authenticating
                    cursorShape: Qt.PointingHandCursor
                    onClicked: loginRoot.submitLogin()
                }
            }

            // Authentication feedback
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: shellController.authError.length > 0
                text: shellController.authError
                color: "#f87171"
                font.pixelSize: 13
            }

            // Account switcher when eligible local accounts exist
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                visible: userAccounts.accounts.length > 0

                Repeater {
                    model: userAccounts.accounts

                    Rectangle {
                        width: accPillText.implicitWidth + 20
                        height: 28
                        radius: 14
                        color: (!loginRoot.manualUserEntry && loginRoot.selectedUsername === modelData.username)
                               ? "#3360a5fa"
                               : (accPillMouse.containsMouse ? "#24ffffff" : "#14ffffff")
                        border.width: 1
                        border.color: (!loginRoot.manualUserEntry && loginRoot.selectedUsername === modelData.username)
                                      ? "#60a5fa" : "#33ffffff"

                        Text {
                            id: accPillText
                            anchors.centerIn: parent
                            text: modelData.displayName
                            color: "#e2e8f0"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: accPillMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                loginRoot.manualUserEntry = false
                                loginRoot.selectedUsername = modelData.username
                                loginRoot.selectedDisplayName = modelData.displayName
                                loginRoot.selectedAvatarUrl = modelData.avatarUrl
                                shellController.clearAuthError()
                                passwordField.forceActiveFocus()
                            }
                        }
                    }
                }
            }
        }
    }
}
