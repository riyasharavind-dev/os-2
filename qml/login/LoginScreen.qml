import QtQuick
import QtQuick.Controls
import "../desktop"

Rectangle {
    id: loginRoot
    anchors.fill: parent
    color: "#0b0f17"
    focus: true

    property bool showPassword: false
    property bool notifDrawerOpen: false
    property bool powerMenuOpen: false
    property string pendingPowerAction: ""
    property string pendingPowerTitle: ""
    property string pendingPowerBody: ""
    property string powerError: ""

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

    Keys.onEscapePressed: {
        if (pendingPowerAction.length > 0) {
            pendingPowerAction = ""
            powerError = ""
        } else if (powerMenuOpen) {
            powerMenuOpen = false
        } else if (notifDrawerOpen) {
            notifDrawerOpen = false
        }
    }

    // Lock Screen Wallpaper
    Image {
        anchors.fill: parent
        source: lockScreenSettings.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // Subtle dark scrim for clock & card readability
    Rectangle {
        anchors.fill: parent
        color: "#52000000"
    }

    // Dismiss popovers on backdrop click
    MouseArea {
        anchors.fill: parent
        onClicked: {
            loginRoot.notifDrawerOpen = false
            loginRoot.powerMenuOpen = false
            if (loginRoot.manualUserEntry) {
                usernameField.forceActiveFocus()
            } else {
                passwordField.forceActiveFocus()
            }
        }
    }

    // Always-visible Dynamic Island (top-center)
    Island {
        id: loginIsland
        visible: lockScreenSettings.showIsland
        anchors.top: parent.top
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        lockedMode: true
        hideSensitive: lockScreenSettings.hideSensitive
        showPreviews: lockScreenSettings.showPreviews
        z: 995
    }

    // Upper-Center Large Digital Clock & Date (below Dynamic Island)
    Column {
        id: clockBlock
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 64
        spacing: 4
        visible: lockScreenSettings.showClock

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            visible: lockScreenSettings.showWeekday || lockScreenSettings.showDate

            Text {
                visible: lockScreenSettings.showWeekday
                text: shellController.clockWeekdayText
                color: "#e2e8f0"
                font.pixelSize: 18
                font.weight: Font.Medium
            }

            Text {
                visible: lockScreenSettings.showWeekday && lockScreenSettings.showDate
                text: "•"
                color: "#94a3b8"
                font.pixelSize: 18
            }

            Text {
                visible: lockScreenSettings.showDate
                text: shellController.clockDateText
                color: "#e2e8f0"
                font.pixelSize: 18
                font.weight: Font.Medium
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: lockScreenSettings.showSeconds
                  ? shellController.clockTimeWithSecondsText
                  : shellController.clockTimeText
            color: "#ffffff"
            font.pixelSize: 60
            font.weight: Font.Light
            font.letterSpacing: 1.0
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
        width: 320
        height: contentCol.implicitHeight
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 54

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
            spacing: 14

            // Centered user avatar
            Rectangle {
                id: avatarCircle
                width: 84
                height: 84
                radius: 42
                anchors.horizontalCenter: parent.horizontalCenter
                color: "#33FFFFFF"
                border.width: 1
                border.color: "#66FFFFFF"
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
                    color: "#ffffff"
                    font.pixelSize: 32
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
                color: "#ffffff"
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }

            // Username input (shown only when manual entry is toggled or no eligible users found)
            TextField {
                id: usernameField
                visible: loginRoot.manualUserEntry
                width: parent.width
                height: 42
                placeholderText: "Username"
                placeholderTextColor: "#cbd5e1"
                color: "#ffffff"
                font.pixelSize: 14
                leftPadding: 14
                rightPadding: 14
                selectByMouse: true
                enabled: !shellController.authenticating
                onTextChanged: shellController.clearAuthError()
                Keys.onReturnPressed: passwordField.forceActiveFocus()
                Keys.onEnterPressed: passwordField.forceActiveFocus()

                background: Rectangle {
                    radius: 21
                    color: "#330F172A"
                    border.width: 1
                    border.color: usernameField.activeFocus ? "#60a5fa" : "#59FFFFFF"
                }
            }

            // Password input + visibility toggle
            Item {
                width: parent.width
                height: 42

                TextField {
                    id: passwordField
                    anchors.fill: parent
                    placeholderText: "Password"
                    placeholderTextColor: "#cbd5e1"
                    color: "#ffffff"
                    font.pixelSize: 14
                    leftPadding: 14
                    rightPadding: 64
                    echoMode: loginRoot.showPassword ? TextInput.Normal : TextInput.Password
                    selectByMouse: true
                    enabled: !shellController.authenticating
                    onTextChanged: shellController.clearAuthError()
                    Keys.onReturnPressed: loginRoot.submitLogin()
                    Keys.onEnterPressed: loginRoot.submitLogin()

                    background: Rectangle {
                        radius: 21
                        color: "#330F172A"
                        border.width: 1
                        border.color: passwordField.activeFocus ? "#60a5fa" : "#59FFFFFF"
                    }
                }

                Rectangle {
                    id: toggleBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    height: 28
                    radius: 14
                    color: toggleMouse.containsMouse ? "#33FFFFFF" : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: loginRoot.showPassword ? "Hide" : "Show"
                        color: "#e2e8f0"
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
                height: 42
                radius: 21
                color: shellController.authenticating
                       ? "#334155"
                       : (loginMouse.pressed ? "#2563eb"
                          : (loginMouse.containsMouse ? "#3b82f6" : "#2f6fed"))

                Text {
                    anchors.centerIn: parent
                    text: shellController.authenticating ? "Signing in..." : "Sign In"
                    color: "#ffffff"
                    font.pixelSize: 14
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
                color: "#fca5a5"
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

    // Bottom-Left System Controls: Notification Button + Power Button
    Row {
        id: bottomLeftBar
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 24
        anchors.bottomMargin: 22
        spacing: 10
        z: 992

        // Notification Button
        Rectangle {
            visible: lockScreenSettings.notificationsEnabled
            width: 38
            height: 38
            radius: 19
            color: loginRoot.notifDrawerOpen ? "#4DFFFFFF" : (bellMouse.containsMouse ? "#33FFFFFF" : "#24FFFFFF")
            border.width: 1
            border.color: "#59FFFFFF"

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
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    ctx.moveTo(4.0, 13.0)
                    ctx.lineTo(14.0, 13.0)
                    ctx.moveTo(5.0, 13.0)
                    ctx.lineTo(5.4, 8.2)
                    ctx.arc(9.0, 8.2, 3.6, Math.PI, 0, false)
                    ctx.lineTo(13.0, 13.0)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(9.0, 14.5, 1.3, 0, Math.PI, false)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(9.0, 3.5, 0.9, 0, Math.PI * 2, false)
                    ctx.fill()
                }
            }

            Rectangle {
                visible: lockScreenSettings.showUnreadBadge && notificationManager.unreadCount > 0
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: -3
                anchors.rightMargin: -3
                width: Math.max(16, countText.implicitWidth + 6)
                height: 16
                radius: 8
                color: "#007aff"

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: notificationManager.unreadCount > 9 ? "9+" : String(notificationManager.unreadCount)
                    color: "#ffffff"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
            }

            MouseArea {
                id: bellMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    loginRoot.powerMenuOpen = false
                    loginRoot.notifDrawerOpen = !loginRoot.notifDrawerOpen
                }
            }
        }

        // Power Button
        Rectangle {
            visible: lockScreenSettings.showPowerControls
            width: 38
            height: 38
            radius: 19
            color: loginRoot.powerMenuOpen ? "#4DFFFFFF" : (pwrBtnMouse.containsMouse ? "#33FFFFFF" : "#24FFFFFF")
            border.width: 1
            border.color: "#59FFFFFF"

            Canvas {
                width: 18
                height: 18
                anchors.centerIn: parent
                antialiasing: true

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    ctx.strokeStyle = "#f8fafc"
                    ctx.lineWidth = 1.8
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    ctx.arc(9, 9.5, 5.5, -Math.PI * 0.3, Math.PI * 1.3, false)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(9, 3.0)
                    ctx.lineTo(9, 8.5)
                    ctx.stroke()
                }
            }

            MouseArea {
                id: pwrBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    loginRoot.notifDrawerOpen = false
                    loginRoot.powerMenuOpen = !loginRoot.powerMenuOpen
                }
            }
        }
    }

    // Privacy-Aware Notification Drawer
    Rectangle {
        visible: loginRoot.notifDrawerOpen && lockScreenSettings.notificationsEnabled
        anchors.left: bottomLeftBar.left
        anchors.bottom: bottomLeftBar.top
        anchors.bottomMargin: 10
        width: 328
        height: Math.min(340, Math.max(96, loginNotifList.contentHeight + 56))
        radius: 16
        color: "#EB0F172A"
        border.width: 1
        border.color: "#4DFFFFFF"
        z: 993

        MouseArea { anchors.fill: parent }

        Text {
            id: notifHdr
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 14
            text: "Notifications"
            color: "#f8fafc"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Text {
            anchors.centerIn: parent
            visible: notificationManager.notifications.length === 0
            text: "No Notifications"
            color: "#94a3b8"
            font.pixelSize: 12
        }

        ListView {
            id: loginNotifList
            anchors.top: notifHdr.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 10
            clip: true
            spacing: 8
            model: notificationManager.notifications
            visible: notificationManager.notifications.length > 0

            delegate: Rectangle {
                width: loginNotifList.width
                height: cardCol.implicitHeight + 18
                radius: 12
                color: "#1FFFFFFF"
                border.width: 1
                border.color: "#26FFFFFF"

                Column {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 9
                    spacing: 3

                    Row {
                        width: parent.width
                        Text {
                            text: modelData.source ? modelData.source : "SYSTEM"
                            color: "#93c5fd"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                        Item { width: 8; height: 1 }
                        Text {
                            text: modelData.timeText ? modelData.timeText : ""
                            color: "#94a3b8"
                            font.pixelSize: 10
                        }
                    }

                    Text {
                        width: parent.width
                        text: lockScreenSettings.hideSensitive
                              ? "Notification"
                              : (modelData.title ? modelData.title : "")
                        color: "#f8fafc"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: lockScreenSettings.hideSensitive
                              ? "Sign in to view notification content."
                              : (modelData.message ? modelData.message : "")
                        color: "#cbd5e1"
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Power Menu
    Rectangle {
        visible: loginRoot.powerMenuOpen && lockScreenSettings.showPowerControls
        anchors.left: bottomLeftBar.left
        anchors.bottom: bottomLeftBar.top
        anchors.bottomMargin: 10
        width: 190
        height: pwrCol.implicitHeight + 16
        radius: 14
        color: "#EB0F172A"
        border.width: 1
        border.color: "#4DFFFFFF"
        z: 993

        MouseArea { anchors.fill: parent }

        Column {
            id: pwrCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 2

            Repeater {
                model: [
                    { id: "suspend",  label: "Sleep",        title: "Put System to Sleep?", body: "The system will suspend to low-power sleep." },
                    { id: "reboot",   label: "Restart...",   title: "Restart System?",      body: "Are you sure you want to restart the computer now?" },
                    { id: "poweroff", label: "Shut Down...", title: "Shut Down System?",    body: "Are you sure you want to shut down the computer now?" }
                ]

                Rectangle {
                    width: pwrCol.width
                    height: 30
                    radius: 7
                    color: pwrItemMouse.containsMouse
                           ? (modelData.id === "poweroff" ? "#dc2626" : "#007aff")
                           : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        text: modelData.label
                        color: "#f8fafc"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: pwrItemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            loginRoot.powerMenuOpen = false
                            loginRoot.powerError = ""
                            loginRoot.pendingPowerAction = modelData.id
                            loginRoot.pendingPowerTitle = modelData.title
                            loginRoot.pendingPowerBody = modelData.body
                        }
                    }
                }
            }
        }
    }

    // Power Confirmation Dialog
    Rectangle {
        visible: loginRoot.pendingPowerAction.length > 0
        anchors.fill: parent
        color: "#66000000"
        z: 998

        MouseArea { anchors.fill: parent }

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
                    text: loginRoot.pendingPowerTitle
                    color: "#0f172a"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }

                Text {
                    width: parent.width
                    text: loginRoot.pendingPowerBody
                    color: "#475569"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }

                Text {
                    visible: loginRoot.powerError.length > 0
                    width: parent.width
                    text: loginRoot.powerError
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
                                loginRoot.pendingPowerAction = ""
                                loginRoot.powerError = ""
                            }
                        }
                    }

                    Rectangle {
                        width: 94
                        height: 32
                        radius: 8
                        color: loginRoot.pendingPowerAction === "poweroff"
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
                                var err = shellController.executePowerAction(loginRoot.pendingPowerAction)
                                if (err && err.length > 0) {
                                    loginRoot.powerError = err
                                } else {
                                    loginRoot.pendingPowerAction = ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
