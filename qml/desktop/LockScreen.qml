import QtQuick
import QtQuick.Controls

/**
 * @brief Native full-screen OS Lock Screen with large clock, password-only PAM unlock,
 * Switch User, privacy-aware Notification Center access, and Power controls.
 */
Rectangle {
    id: lockRoot
    anchors.fill: parent
    color: "#0b0f17"
    focus: true

    property bool showPassword: false
    property bool switchUserOpen: false
    property bool notifDrawerOpen: false
    property bool powerMenuOpen: false
    property bool quickControlOpen: false
    property string lockNoticeText: ""
    property string pendingPowerAction: ""
    property string pendingPowerTitle: ""
    property string pendingPowerBody: ""
    property string powerError: ""
    readonly property string formattedClockTime: {
        if (lockScreenSettings.clockTimeFormat === "24-hour") {
            return lockScreenSettings.showSeconds
                   ? shellController.clockTime24WithSecondsText
                   : shellController.clockTime24Text
        }
        return lockScreenSettings.showSeconds
               ? shellController.clockTimeWithSecondsText
               : shellController.clockTimeText
    }
    readonly property string formattedClockDate: {
        if (lockScreenSettings.clockDateFormat === "day-month")
            return shellController.clockDateDayFirstText
        if (lockScreenSettings.clockDateFormat === "long")
            return shellController.clockDateFullText
        return shellController.clockDateText
    }
    readonly property real clockScaleFactor: lockScreenSettings.clockSize === "small"
                                            ? 0.8
                                            : (lockScreenSettings.clockSize === "large" ? 1.2 : 1.0)
    readonly property string clockFontFamilyName: lockScreenSettings.clockFontFamily === "serif"
                                                  ? "Serif"
                                                  : (lockScreenSettings.clockFontFamily === "monospace"
                                                     ? "Monospace"
                                                     : "Sans Serif")

    readonly property var currentAccount: {
        var list = userAccounts.accounts
        for (var i = 0; i < list.length; ++i) {
            if (list[i].username === shellController.activeUsername) {
                return list[i]
            }
        }
        return {
            username: shellController.activeUsername,
            displayName: shellController.activeUsername,
            avatarUrl: ""
        }
    }

    onVisibleChanged: {
        if (visible) {
            userAccounts.refresh()
            passwordField.text = ""
            switchUserOpen = false
            notifDrawerOpen = false
            powerMenuOpen = false
            quickControlOpen = false
            lockNoticeText = ""
            pendingPowerAction = ""
            powerError = ""
            passwordField.forceActiveFocus()
            if (biometricAuth.faceUnlockEnabled && biometricAuth.enrolled) {
                biometricAuth.startLockScreenAuth()
            }
        } else {
            biometricAuth.cancelLockScreenAuth()
        }
    }

    Keys.onEscapePressed: {
        if (pendingPowerAction.length > 0) {
            pendingPowerAction = ""
            powerError = ""
        } else if (powerMenuOpen) {
            powerMenuOpen = false
        } else if (notifDrawerOpen) {
            notifDrawerOpen = false
        } else if (switchUserOpen) {
            switchUserOpen = false
        } else if (quickControlOpen || lockNoticeText.length > 0) {
            quickControlOpen = false
            lockNoticeText = ""
        }
    }

    // Independent Lock Screen Wallpaper
    Image {
        anchors.fill: parent
        source: lockScreenSettings.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // Subtle dark scrim for text & clock readability
    Rectangle {
        anchors.fill: parent
        color: "#44000000"
    }

    // Consume backdrop clicks to dismiss popovers
    MouseArea {
        anchors.fill: parent
        onClicked: {
            lockRoot.switchUserOpen = false
            lockRoot.notifDrawerOpen = false
            lockRoot.powerMenuOpen = false
            lockRoot.quickControlOpen = false
            lockRoot.lockNoticeText = ""
            passwordField.forceActiveFocus()
        }
    }

    // Shake animation on incorrect password
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: authCard; property: "xOffset"; to: -10; duration: 50 }
        NumberAnimation { target: authCard; property: "xOffset"; to: 10; duration: 50 }
        NumberAnimation { target: authCard; property: "xOffset"; to: -6; duration: 50 }
        NumberAnimation { target: authCard; property: "xOffset"; to: 6; duration: 50 }
        NumberAnimation { target: authCard; property: "xOffset"; to: 0; duration: 50 }
    }

    Connections {
        target: shellController
        function onAuthErrorChanged() {
            if (lockRoot.visible && shellController.authError.length > 0) {
                passwordField.text = ""
                passwordField.forceActiveFocus()
                shakeAnim.start()
            }
        }
    }

    // Clock & Date Block (positioned behind Depth Effect Foreground Cutout!)
    Item {
        id: clockBlock
        z: 1
        visible: lockScreenSettings.showClock
        anchors.top: parent.top
        anchors.topMargin: lockScreenSettings.clockPosition === "left" ? 72 : 64
        anchors.left: lockScreenSettings.clockPosition === "left" ? parent.left : undefined
        anchors.leftMargin: lockScreenSettings.clockPosition === "left" ? 48 : 0
        anchors.horizontalCenter: lockScreenSettings.clockPosition === "top" ? parent.horizontalCenter : undefined
        width: lockScreenSettings.clockStyle === "editorial" ? editorialCol.implicitWidth : classicCol.implicitWidth
        height: lockScreenSettings.clockStyle === "editorial" ? editorialCol.implicitHeight : classicCol.implicitHeight

        // Classic Horizontal Clock
        Column {
            id: classicCol
            visible: lockScreenSettings.clockStyle === "classic"
            spacing: 4

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                visible: lockScreenSettings.showWeekday || lockScreenSettings.showDate

                Text {
                    visible: lockScreenSettings.showWeekday
                    text: shellController.clockWeekdayText
                    color: "#e2e8f0"
                    font.pixelSize: 18 * lockRoot.clockScaleFactor
                    font.weight: Font.Medium
                    font.family: lockRoot.clockFontFamilyName
                }
                Text {
                    visible: lockScreenSettings.showWeekday && lockScreenSettings.showDate
                    text: "•"
                    color: "#94a3b8"
                    font.pixelSize: 18 * lockRoot.clockScaleFactor
                    font.family: lockRoot.clockFontFamilyName
                }
                Text {
                    visible: lockScreenSettings.showDate
                    text: lockRoot.formattedClockDate
                    color: "#e2e8f0"
                    font.pixelSize: 18 * lockRoot.clockScaleFactor
                    font.weight: Font.Medium
                    font.family: lockRoot.clockFontFamilyName
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lockRoot.formattedClockTime
                color: "#ffffff"
                font.pixelSize: 60 * lockRoot.clockScaleFactor
                font.weight: Font.Light
                font.letterSpacing: 1
                font.family: lockRoot.clockFontFamilyName
            }
        }

        // Editorial Stacked Clock (Reference Image style: Date/Weekday + stacked HH / MM)
        Column {
            id: editorialCol
            visible: lockScreenSettings.clockStyle !== "classic"
            spacing: 2

            Row {
                spacing: 8
                visible: lockScreenSettings.showDate || lockScreenSettings.showWeekday
                Text {
                    visible: lockScreenSettings.showDate
                    text: lockRoot.formattedClockDate
                    color: "#f8fafc"
                    font.pixelSize: 16 * lockRoot.clockScaleFactor
                    font.bold: true
                    font.family: lockRoot.clockFontFamilyName
                }
                Text {
                    visible: lockScreenSettings.showWeekday
                    text: shellController.clockWeekdayText
                    color: "#e2e8f0"
                    font.pixelSize: 16 * lockRoot.clockScaleFactor
                    font.weight: Font.Medium
                    font.family: lockRoot.clockFontFamilyName
                }
            }

            Text {
                text: lockRoot.formattedClockTime.split(":")[0]
                color: "#f8fafc"
                font.pixelSize: 92 * lockRoot.clockScaleFactor
                font.bold: true
                lineHeight: 0.88
                font.family: lockRoot.clockFontFamilyName
            }
            Text {
                text: lockRoot.formattedClockTime.split(":").slice(1).join(":")
                color: "#D9F8FAFC"
                font.pixelSize: 92 * lockRoot.clockScaleFactor
                font.bold: true
                lineHeight: 0.88
                font.family: lockRoot.clockFontFamilyName
            }
        }
    }

    // Depth Effect Foreground Subject Cutout (layered ABOVE the clock, BELOW authCard/controls)
    Image {
        id: depthForegroundImage
        z: 2
        anchors.fill: parent
        visible: lockScreenSettings.depthEffectEnabled &&
                 lockScreenSettings.depthSupported &&
                 lockScreenSettings.depthForegroundUrl.length > 0
        source: visible ? lockScreenSettings.depthForegroundUrl : ""
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // Charging Indicator Pill (shows real batteryMonitor state when enabled)
    Rectangle {
        id: chargingPill
        z: 5
        visible: lockScreenSettings.showChargingIndicator && batteryMonitor.available
        anchors.top: lockScreenSettings.chargingPosition === "top-right" ? parent.top : undefined
        anchors.right: lockScreenSettings.chargingPosition === "top-right" ? parent.right : undefined
        anchors.topMargin: 16
        anchors.rightMargin: 20
        anchors.bottom: lockScreenSettings.chargingPosition === "bottom-center" ? parent.bottom : undefined
        anchors.horizontalCenter: lockScreenSettings.chargingPosition === "bottom-center" ? parent.horizontalCenter : undefined
        anchors.bottomMargin: 22
        height: 30
        width: chargingRow.implicitWidth + 20
        radius: 15
        color: batteryMonitor.charging ? "#CC166534" : "#991E293B"
        border.width: 1
        border.color: batteryMonitor.charging ? "#4ADE80" : "#4DFFFFFF"

        Row {
            id: chargingRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: batteryMonitor.charging ? "⚡" : "🔋"
                color: "#ffffff"
                font.pixelSize: 12
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: batteryMonitor.charging
                      ? "Charging " + batteryMonitor.percentage + "%"
                      : (batteryMonitor.full ? "Fully charged" : "Battery " + batteryMonitor.percentage + "%")
                color: "#f8fafc"
                font.pixelSize: 12
                font.bold: true
            }
        }
    }

    // Centered Password-Only User Authentication Card
    Item {
        id: authCard
        z: 4
        width: 310
        height: authCol.implicitHeight
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 54

        property real xOffset: 0
        transform: Translate { x: authCard.xOffset }

        Column {
            id: authCol
            width: parent.width
            spacing: 14

            // User Profile Picture / Monogram
            Rectangle {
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
                    source: lockRoot.currentAccount.avatarUrl ? lockRoot.currentAccount.avatarUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: lockRoot.currentAccount.avatarUrl && lockRoot.currentAccount.avatarUrl.length > 0
                }

                Text {
                    anchors.centerIn: parent
                    visible: !lockRoot.currentAccount.avatarUrl || lockRoot.currentAccount.avatarUrl.length === 0
                    text: {
                        var n = lockRoot.currentAccount.displayName || lockRoot.currentAccount.username || "U"
                        return n.charAt(0).toUpperCase()
                    }
                    color: "#ffffff"
                    font.pixelSize: 32
                    font.weight: Font.Medium
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lockRoot.currentAccount.displayName || lockRoot.currentAccount.username
                color: "#ffffff"
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }

            // Password-only input + visibility toggle + unlock arrow
            Item {
                width: parent.width
                height: 42

                TextField {
                    id: passwordField
                    anchors.fill: parent
                    placeholderText: "Enter Password"
                    placeholderTextColor: "#cbd5e1"
                    color: "#ffffff"
                    font.pixelSize: 14
                    leftPadding: 14
                    rightPadding: 92
                    echoMode: lockRoot.showPassword ? TextInput.Normal : TextInput.Password
                    enabled: !shellController.authenticating
                    onTextChanged: shellController.clearAuthError()
                    Keys.onReturnPressed: shellController.attemptUnlock(passwordField.text)
                    Keys.onEnterPressed: shellController.attemptUnlock(passwordField.text)

                    background: Rectangle {
                        radius: 21
                        color: "#4D0F172A"
                        border.width: 1
                        border.color: passwordField.activeFocus ? "#99FFFFFF" : "#4DFFFFFF"
                    }
                }

                Rectangle {
                    anchors.right: unlockBtn.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 26
                    radius: 13
                    color: visMouse.containsMouse ? "#33FFFFFF" : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: lockRoot.showPassword ? "Hide" : "Show"
                        color: "#e2e8f0"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: visMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: lockRoot.showPassword = !lockRoot.showPassword
                    }
                }

                Rectangle {
                    id: unlockBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 15
                    color: shellController.authenticating
                           ? "#475569"
                           : (unlockMouse.containsMouse ? "#3b82f6" : "#2563eb")

                    Text {
                        anchors.centerIn: parent
                        text: shellController.authenticating ? "…" : "→"
                        color: "#ffffff"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: unlockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !shellController.authenticating
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            biometricAuth.cancelLockScreenAuth()
                            shellController.attemptUnlock(passwordField.text)
                        }
                    }
                }
            }

            // Face Unlock status, shutter-closed guidance & Retry / Use Password actions
            Column {
                width: parent.width
                spacing: 8
                visible: biometricAuth.faceUnlockEnabled &&
                         biometricAuth.enrolled &&
                         biometricAuth.state !== "idle" &&
                         biometricAuth.state !== "password_fallback"

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    visible: biometricAuth.statusMessage.length > 0
                    text: biometricAuth.statusMessage
                    color: (biometricAuth.state === "camera_unavailable" || biometricAuth.state === "auth_failed")
                           ? "#fca5a5"
                           : "#e2e8f0"
                    font.pixelSize: 12
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    visible: biometricAuth.state === "camera_unavailable" || biometricAuth.state === "auth_failed"

                    Rectangle {
                        width: 96
                        height: 28
                        radius: 14
                        color: "#33FFFFFF"
                        border.width: 1
                        border.color: "#59FFFFFF"
                        Text {
                            anchors.centerIn: parent
                            text: "Retry"
                            color: "#ffffff"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: biometricAuth.startLockScreenAuth()
                        }
                    }

                    Rectangle {
                        width: 112
                        height: 28
                        radius: 14
                        color: "#2563eb"
                        Text {
                            anchors.centerIn: parent
                            text: "Use Password"
                            color: "#ffffff"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                biometricAuth.switchToPasswordFallback()
                                passwordField.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // Auth error feedback
            Text {
                visible: shellController.authError.length > 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: shellController.authError
                color: "#fca5a5"
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            // Switch User button
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: switchLabel.implicitWidth + 24
                height: 28
                radius: 14
                color: switchBtnMouse.containsMouse ? "#33FFFFFF" : "#1FFFFFFF"
                border.width: 1
                border.color: "#4DFFFFFF"

                Text {
                    id: switchLabel
                    anchors.centerIn: parent
                    text: "Switch User"
                    color: "#f8fafc"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: switchBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        lockRoot.notifDrawerOpen = false
                        lockRoot.powerMenuOpen = false
                        lockRoot.switchUserOpen = !lockRoot.switchUserOpen
                    }
                }
            }
        }
    }

    // Switch User Picker Popup
    Rectangle {
        visible: lockRoot.switchUserOpen
        anchors.top: authCard.bottom
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        width: 240
        height: switchCol.implicitHeight + 16
        radius: 14
        color: "#EB0F172A"
        border.width: 1
        border.color: "#4DFFFFFF"
        z: 992

        MouseArea { anchors.fill: parent }

        Column {
            id: switchCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 4

            Repeater {
                model: userAccounts.accounts

                Rectangle {
                    width: switchCol.width
                    height: 36
                    radius: 8
                    color: accMouse.containsMouse ? "#007aff" : "transparent"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.displayName +
                                  (modelData.username === shellController.activeUsername ? " (Current)" : "")
                            color: "#f8fafc"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: accMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            lockRoot.switchUserOpen = false
                            if (modelData.username !== shellController.activeUsername) {
                                shellController.logout()
                            }
                        }
                    }
                }
            }
        }
    }

    // Bottom-Left Notification & Power Controls
    Row {
        id: bottomLeftBar
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20
        anchors.bottomMargin: 20
        spacing: 10
        z: 992

        // Notification Bell Button
        Rectangle {
            visible: lockScreenSettings.notificationsEnabled
            width: 38
            height: 38
            radius: 19
            color: lockRoot.notifDrawerOpen ? "#4DFFFFFF" : (bellMouse.containsMouse ? "#33FFFFFF" : "#24FFFFFF")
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

            // Unread count badge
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
                    lockRoot.powerMenuOpen = false
                    lockRoot.switchUserOpen = false
                    lockRoot.notifDrawerOpen = !lockRoot.notifDrawerOpen
                }
            }
        }

        // Power Button
        Rectangle {
            visible: lockScreenSettings.showPowerControls
            width: 38
            height: 38
            radius: 19
            color: lockRoot.powerMenuOpen ? "#4DFFFFFF" : (pwrBtnMouse.containsMouse ? "#33FFFFFF" : "#24FFFFFF")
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
                    lockRoot.notifDrawerOpen = false
                    lockRoot.switchUserOpen = false
                    lockRoot.powerMenuOpen = !lockRoot.powerMenuOpen
                }
            }
        }
    }

    // Lock Screen Privacy-Aware Notification Drawer
    Rectangle {
        visible: lockRoot.notifDrawerOpen && lockScreenSettings.notificationsEnabled
        anchors.left: bottomLeftBar.left
        anchors.bottom: bottomLeftBar.top
        anchors.bottomMargin: 10
        width: 328
        height: Math.min(340, Math.max(96, lockNotifList.contentHeight + 56))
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
            id: lockNotifList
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
                width: lockNotifList.width
                height: cardCol.implicitHeight + (lockScreenSettings.notificationLayout === "compact" ? 12 : 18)
                radius: lockScreenSettings.notificationLayout === "compact" ? 8 : 12
                color: "#1FFFFFFF"
                border.width: 1
                border.color: "#26FFFFFF"

                Column {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 9
                    spacing: lockScreenSettings.notificationLayout === "compact" ? 1 : 3

                    Row {
                        width: parent.width
                        Text {
                            text: modelData.source ? modelData.source : "SYSTEM"
                            color: "#93c5fd"
                            font.pixelSize: lockScreenSettings.notificationLayout === "compact" ? 9 : 10
                            font.weight: Font.DemiBold
                        }
                        Item { width: 8; height: 1 }
                        Text {
                            text: modelData.timeText ? modelData.timeText : ""
                            color: "#94a3b8"
                            font.pixelSize: lockScreenSettings.notificationLayout === "compact" ? 9 : 10
                        }
                    }

                    Text {
                        width: parent.width
                        text: lockScreenSettings.hideSensitive || !lockScreenSettings.showPreviews
                              ? "Notification"
                              : (modelData.title ? modelData.title : "")
                        color: "#f8fafc"
                        font.pixelSize: lockScreenSettings.notificationLayout === "compact" ? 11 : 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: lockScreenSettings.hideSensitive || !lockScreenSettings.showPreviews
                              ? "Unlock to view notification content."
                              : (modelData.message ? modelData.message : "")
                        color: "#cbd5e1"
                        font.pixelSize: lockScreenSettings.notificationLayout === "compact" ? 10 : 11
                        wrapMode: Text.WordWrap
                        maximumLineCount: lockScreenSettings.notificationLayout === "compact" ? 1 : 2
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Lock Screen Power Menu
    Rectangle {
        visible: lockRoot.powerMenuOpen && lockScreenSettings.showPowerControls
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
                            lockRoot.powerMenuOpen = false
                            lockRoot.powerError = ""
                            lockRoot.pendingPowerAction = modelData.id
                            lockRoot.pendingPowerTitle = modelData.title
                            lockRoot.pendingPowerBody = modelData.body
                        }
                    }
                }
            }
        }
    }

    // Power Confirmation Dialog
    Rectangle {
        visible: lockRoot.pendingPowerAction.length > 0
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
                    text: lockRoot.pendingPowerTitle
                    color: "#0f172a"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }

                Text {
                    width: parent.width
                    text: lockRoot.pendingPowerBody
                    color: "#475569"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }

                Text {
                    visible: lockRoot.powerError.length > 0
                    width: parent.width
                    text: lockRoot.powerError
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
                                lockRoot.pendingPowerAction = ""
                                lockRoot.powerError = ""
                            }
                        }
                    }

                    Rectangle {
                        width: 94
                        height: 32
                        radius: 8
                        color: lockRoot.pendingPowerAction === "poweroff"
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
                                var err = shellController.executePowerAction(lockRoot.pendingPowerAction)
                                if (err && err.length > 0) {
                                    lockRoot.powerError = err
                                } else {
                                    lockRoot.pendingPowerAction = ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Bottom-Right Control Center Icon (respects showControlCenterIcon & allowControlCenterWhenLocked)
    Rectangle {
        id: lockCcButton
        z: 992
        visible: lockScreenSettings.showControlCenterIcon
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 20
        anchors.bottomMargin: 20
        width: 38
        height: 38
        radius: 19
        color: lockRoot.quickControlOpen ? "#4DFFFFFF" : (lockCcMouse.containsMouse ? "#33FFFFFF" : "#24FFFFFF")
        border.width: 1
        border.color: "#59FFFFFF"

        Text {
            anchors.centerIn: parent
            text: "🎛"
            color: "#f8fafc"
            font.pixelSize: 16
        }

        MouseArea {
            id: lockCcMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                lockRoot.switchUserOpen = false
                lockRoot.notifDrawerOpen = false
                lockRoot.powerMenuOpen = false
                if (!lockScreenSettings.allowControlCenterWhenLocked) {
                    lockRoot.quickControlOpen = false
                    lockRoot.lockNoticeText = "Unlock device to access Control Center."
                    passwordField.forceActiveFocus()
                } else {
                    lockRoot.lockNoticeText = ""
                    lockRoot.quickControlOpen = !lockRoot.quickControlOpen
                }
            }
        }
    }

    // Security Notice Pill when Control Center is restricted while locked
    Rectangle {
        z: 993
        visible: lockRoot.lockNoticeText.length > 0
        anchors.right: lockCcButton.right
        anchors.bottom: lockCcButton.top
        anchors.bottomMargin: 10
        width: lockNoticeLbl.implicitWidth + 24
        height: 32
        radius: 16
        color: "#CC0f172a"
        border.width: 1
        border.color: "#4DFFFFFF"
        Text {
            id: lockNoticeLbl
            anchors.centerIn: parent
            text: lockRoot.lockNoticeText
            color: "#f8fafc"
            font.pixelSize: 12
        }
    }

    // Restricted Lock-Screen Quick Controls (Volume / Brightness / Media only — no Settings or Wi-Fi credentials)
    Rectangle {
        z: 993
        visible: lockRoot.quickControlOpen && lockScreenSettings.allowControlCenterWhenLocked
        anchors.right: lockCcButton.right
        anchors.bottom: lockCcButton.top
        anchors.bottomMargin: 10
        width: 260
        height: quickLockCol.implicitHeight + 24
        radius: 16
        color: "#D917171C"
        border.width: 1
        border.color: "#44FFFFFF"

        Column {
            id: quickLockCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Text { text: "Quick Controls (Locked)"; color: "#f8fafc"; font.pixelSize: 13; font.bold: true }

            Row {
                width: parent.width
                spacing: 8
                Text { text: controlCenter.muted ? "🔇" : "🔊"; color: "#f8fafc"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Volume: " + controlCenter.volume + "%"; color: "#cbd5e1"; font.pixelSize: 12; width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {
                    width: 28; height: 24; radius: 6; color: "#26FFFFFF"
                    Text { anchors.centerIn: parent; text: "-"; color: "#ffffff"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.setVolume(Math.max(0, controlCenter.volume - 10)) }
                }
                Rectangle {
                    width: 28; height: 24; radius: 6; color: "#26FFFFFF"
                    Text { anchors.centerIn: parent; text: "+"; color: "#ffffff"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.setVolume(Math.min(100, controlCenter.volume + 10)) }
                }
            }

            Row {
                visible: controlCenter.brightnessAvailable
                width: parent.width
                spacing: 8
                Text { text: "☀"; color: "#f8fafc"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Brightness: " + controlCenter.brightness + "%"; color: "#cbd5e1"; font.pixelSize: 12; width: parent.width - 96; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {
                    width: 28; height: 24; radius: 6; color: "#26FFFFFF"
                    Text { anchors.centerIn: parent; text: "-"; color: "#ffffff"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.setBrightness(Math.max(5, controlCenter.brightness - 10)) }
                }
                Rectangle {
                    width: 28; height: 24; radius: 6; color: "#26FFFFFF"
                    Text { anchors.centerIn: parent; text: "+"; color: "#ffffff"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: controlCenter.setBrightness(Math.min(100, controlCenter.brightness + 10)) }
                }
            }
        }
    }
}
