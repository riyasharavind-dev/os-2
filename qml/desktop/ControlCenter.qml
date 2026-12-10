import QtQuick
import QtQuick.Controls
import "../theme" as Design
import "../icons" as Icons
import "../components" as Components

/**
 * Compact Control Center following Desktop → Control Center in the OS Figma
 * file. Optional feature UI is loaded as separate QML modules so a component
 * load error can be contained and reported without invalidating DesktopScreen.
 */
Rectangle {
    id: panelRoot
    objectName: "controlCenterRoot"

    property bool open: false
    property url connectivityModuleSource: Qt.resolvedUrl("ControlCenterConnectivity.qml")
    property url mediaModuleSource: Qt.resolvedUrl("ControlCenterMedia.qml")
    property url brightnessSliderSource: Qt.resolvedUrl("ControlCenterSlider.qml")
    property url volumeSliderSource: Qt.resolvedUrl("ControlCenterSlider.qml")
    property string feedbackMessage: ""

    readonly property color resolvedPanelColor: Design.Theme.colors.controlCenterPanel
    readonly property string wifiStatusMessage: connectivityModule.item
            ? connectivityModule.item.wifiStatusMessage : ""
    readonly property var quickActionIds: [
        "powerMode", "doNotDisturb", "nightLight", "darkMode", "screenshot", "batterySaver"
    ]

    signal closeRequested()

    width: Math.min(Design.Theme.dimensions.controlCenterWidth, parent ? parent.width - 16 : 279)
    height: Math.min(Design.Theme.dimensions.controlCenterHeight, parent ? parent.height - 72 : 454)
    radius: Design.Theme.dimensions.controlCenterPanelRadius
    color: Design.Theme.colors.controlCenterPanel
    border.width: Design.Theme.dimensions.borderWidth
    border.color: Design.Theme.colors.border
    visible: opacity > 0.01
    opacity: open ? 1 : 0

    anchors.right: parent ? parent.right : undefined
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.rightMargin: Design.Theme.dimensions.controlCenterRightMargin
    anchors.bottomMargin: Design.Theme.dimensions.controlCenterBottomMargin

    Behavior on opacity {
        NumberAnimation { duration: Design.Theme.effects.controlCenterTransitionDuration; easing.type: Easing.OutCubic }
    }

    onOpenChanged: {
        if (open) {
            // WifiService refresh is asynchronous; other controller state is
            // already maintained by its existing timer, so opening the panel
            // does not start a second synchronous probe cycle.
            if (typeof wifiService !== "undefined") wifiService.refresh()
        } else {
            feedbackMessage = ""
        }
    }

    function quickActionLabel(index) {
        return ["Power Mode", "Do Not Disturb", "Night Light", "Dark Mode", "Screenshot", "Battery Saver"][index] || ""
    }

    function quickActionIcon(index) {
        return ["powerMode", "notifications", "nightLight", "darkMode", "screenshot", "battery"][index] || "unknown"
    }

    function quickActionAvailable(index) {
        if (typeof controlCenter === "undefined") return false
        if (index === 0 || index === 5) return controlCenter.powerModeAvailable
        if (index === 1) return typeof notificationManager !== "undefined" && notificationManager !== null
        if (index === 2) return controlCenter.nightLightAvailable
        return index === 3 || index === 4
    }

    function quickActionActive(index) {
        if (typeof controlCenter === "undefined") return false
        if (index === 0) return controlCenter.powerMode === "performance"
        if (index === 1) return typeof notificationManager !== "undefined"
                                  && notificationManager !== null && notificationManager.doNotDisturb
        if (index === 2) return controlCenter.nightLight
        if (index === 3) return controlCenter.darkMode
        if (index === 5) return controlCenter.batterySaver
        return false
    }

    function triggerQuickAction(index) {
        if (!quickActionAvailable(index)) return
        if (index === 0) {
            controlCenter.setPowerMode(controlCenter.powerMode === "performance" ? "balanced" : "performance")
        } else if (index === 1) {
            controlCenter.setDoNotDisturb(!notificationManager.doNotDisturb)
        } else if (index === 2) {
            controlCenter.setNightLight(!controlCenter.nightLight)
        } else if (index === 3) {
            controlCenter.setDarkMode(!controlCenter.darkMode)
        } else if (index === 4) {
            var screenshotPath = controlCenter.captureScreenshot()
            if (screenshotPath.length > 0) closeRequested()
            else feedbackMessage = controlCenter.lastFeedback
        } else if (index === 5) {
            controlCenter.setBatterySaver(!controlCenter.batterySaver)
        }
    }

    // Keep outside-click dismissal owned by DesktopScreen, and consume clicks
    // inside this panel so they cannot close it accidentally.
    MouseArea {
        anchors.fill: parent
        onPressed: function(mouse) { mouse.accepted = true }
    }

    Loader {
        id: connectivityModule
        objectName: "controlCenterConnectivityModule"
        x: Design.Theme.dimensions.controlCenterCardX
        y: Design.Theme.dimensions.controlCenterCardY
        width: Design.Theme.dimensions.controlCenterCardWidth
        height: Design.Theme.dimensions.controlCenterCardHeight
        active: panelRoot.open
        asynchronous: true
        source: panelRoot.connectivityModuleSource
        onLoaded: {
            item.wifiBackend = typeof wifiService !== "undefined" ? wifiService : null
            item.radioBackend = typeof controlCenter !== "undefined" ? controlCenter : null
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("Control Center connectivity module failed to load")
            }
        }
    }

    Rectangle {
        objectName: "controlCenterConnectivityFallback"
        x: connectivityModule.x
        y: connectivityModule.y
        width: connectivityModule.width
        height: connectivityModule.height
        radius: Design.Theme.dimensions.controlCenterCardRadius
        color: Design.Theme.colors.controlCenterCard
        border.width: Design.Theme.dimensions.borderWidth
        border.color: Design.Theme.colors.border
        visible: panelRoot.open && connectivityModule.status === Loader.Error
        Text {
            anchors.fill: parent
            anchors.margins: 10
            text: "Connectivity controls are temporarily unavailable."
            wrapMode: Text.WordWrap
            color: Design.Theme.colors.textSecondary
            font.family: Design.Theme.typography.family
            font.pixelSize: Design.Theme.typography.small
            verticalAlignment: Text.AlignVCenter
        }
    }

    Connections {
        target: connectivityModule.item
        function onFeedbackRequested(message) { panelRoot.feedbackMessage = message }
    }

    Loader {
        id: mediaModule
        objectName: "controlCenterMediaModule"
        x: Design.Theme.dimensions.controlCenterCardX
           + Design.Theme.dimensions.controlCenterCardWidth
           + Design.Theme.dimensions.controlCenterCardGap
        y: Design.Theme.dimensions.controlCenterCardY
        width: Design.Theme.dimensions.controlCenterCardWidth
        height: Design.Theme.dimensions.controlCenterCardHeight
        active: panelRoot.open
        asynchronous: true
        source: panelRoot.mediaModuleSource
        onLoaded: item.audioBackend = typeof audioManager !== "undefined" ? audioManager : null
        onStatusChanged: {
            if (status === Loader.Error) console.warn("Control Center media module failed to load")
        }
    }

    Rectangle {
        objectName: "controlCenterMediaFallback"
        x: mediaModule.x
        y: mediaModule.y
        width: mediaModule.width
        height: mediaModule.height
        radius: Design.Theme.dimensions.controlCenterCardRadius
        color: Design.Theme.colors.controlCenterCard
        border.width: Design.Theme.dimensions.borderWidth
        border.color: Design.Theme.colors.border
        visible: panelRoot.open && mediaModule.status === Loader.Error
        Text {
            anchors.fill: parent
            anchors.margins: 10
            text: "Media controls are temporarily unavailable."
            wrapMode: Text.WordWrap
            color: Design.Theme.colors.textSecondary
            font.family: Design.Theme.typography.family
            font.pixelSize: Design.Theme.typography.small
            verticalAlignment: Text.AlignVCenter
        }
    }

    // The Figma contains a 4x3 grid. Only actions with existing, real backend
    // operations are populated; unsupported positions remain empty.
    Grid {
        objectName: "controlCenterFeatureSlots"
        x: Design.Theme.dimensions.controlCenterGridX
        y: Design.Theme.dimensions.controlCenterGridY
        columns: 4
        rows: 3
        columnSpacing: Design.Theme.dimensions.controlCenterGridColumnGap
        rowSpacing: Design.Theme.dimensions.controlCenterGridRowGap

        Repeater {
            model: 12
            delegate: Rectangle {
                objectName: "controlCenterFutureSlot"
                width: Design.Theme.dimensions.controlCenterTileSize
                height: Design.Theme.dimensions.controlCenterTileSize
                radius: Design.Theme.dimensions.controlCenterTileRadius
                border.width: Design.Theme.dimensions.borderWidth
                border.color: Design.Theme.colors.border

                readonly property bool actionAvailable: index < panelRoot.quickActionIds.length
                        && panelRoot.quickActionAvailable(index)
                readonly property bool actionActive: actionAvailable && panelRoot.quickActionActive(index)

                Components.PhosphorIcon {
                    anchors.centerIn: parent
                    visible: parent.actionAvailable
                    name: panelRoot.quickActionIcon(index)
                    iconSize: 22
                    weight: "regular"
                    opacity: parent.actionAvailable ? 1.0 : 0.48
                }

                MouseArea {
                    id: quickActionMouse
                    anchors.fill: parent
                    visible: parent.actionAvailable
                    hoverEnabled: true
                    cursorShape: parent.actionAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: panelRoot.quickActionLabel(index)
                    ToolTip.visible: containsMouse && parent.actionAvailable
                    ToolTip.text: panelRoot.quickActionLabel(index)
                    ToolTip.delay: 350
                    onClicked: panelRoot.triggerQuickAction(index)
                }

                color: actionActive ? Design.Theme.colors.controlCenterTileActive
                                    : (quickActionMouse.containsMouse
                                       ? Design.Theme.colors.controlCenterTileHover
                                       : Design.Theme.colors.controlCenterTile)
            }
        }
    }

    Text {
        objectName: "controlCenterAvailabilityMessage"
        x: Design.Theme.dimensions.controlCenterStatusX
        y: Design.Theme.dimensions.controlCenterStatusY
        width: Design.Theme.dimensions.controlCenterStatusWidth
        height: Design.Theme.dimensions.controlCenterStatusHeight
        visible: panelRoot.open && panelRoot.wifiStatusMessage.length > 0
        text: panelRoot.wifiStatusMessage
        wrapMode: Text.WordWrap
        color: Design.Theme.colors.textSecondary
        font.family: Design.Theme.typography.family
        font.pixelSize: Design.Theme.typography.small
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Connections {
        target: typeof wifiService !== "undefined" ? wifiService : null
        function onErrorMessageChanged() {
            if (wifiService.errorMessage.length > 0) panelRoot.feedbackMessage = wifiService.errorMessage
        }
    }
    Connections {
        target: typeof controlCenter !== "undefined" ? controlCenter : null
        function onFeedbackChanged() {
            if (controlCenter.lastFeedback.length > 0) panelRoot.feedbackMessage = controlCenter.lastFeedback
        }
    }

    Loader {
        id: brightnessSliderModule
        objectName: "controlCenterBrightnessSlider"
        x: Design.Theme.dimensions.controlCenterSliderX
        y: Design.Theme.dimensions.controlCenterBrightnessY
        width: Design.Theme.dimensions.controlCenterSliderWidth
        height: Design.Theme.dimensions.controlCenterSliderHeight
        active: panelRoot.open
        asynchronous: true
        source: panelRoot.brightnessSliderSource
        onLoaded: {
            item.label = "Brightness"
            item.iconName = "brightness"
        }
    }
    Binding {
        target: brightnessSliderModule.item
        property: "available"
        value: typeof controlCenter !== "undefined" && controlCenter.brightnessAvailable
        when: brightnessSliderModule.item !== null
    }
    Binding {
        target: brightnessSliderModule.item
        property: "value"
        value: typeof controlCenter !== "undefined" ? controlCenter.brightness : 0
        when: brightnessSliderModule.item !== null
    }
    Connections {
        target: brightnessSliderModule.item
        function onValueRequested(nextValue) {
            if (typeof controlCenter !== "undefined") controlCenter.setBrightness(nextValue)
        }
    }
    Rectangle {
        objectName: "controlCenterBrightnessFallback"
        x: brightnessSliderModule.x
        y: brightnessSliderModule.y
        width: brightnessSliderModule.width
        height: brightnessSliderModule.height
        radius: 4
        color: Design.Theme.colors.controlCenterCard
        visible: panelRoot.open && brightnessSliderModule.status === Loader.Error
        Text {
            anchors.fill: parent
            text: "Brightness control unavailable"
            color: Design.Theme.colors.textSecondary
            font.family: Design.Theme.typography.family
            font.pixelSize: Design.Theme.typography.small
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Loader {
        id: volumeSliderModule
        objectName: "controlCenterVolumeSlider"
        x: Design.Theme.dimensions.controlCenterSliderX
        y: Design.Theme.dimensions.controlCenterVolumeY
        width: Design.Theme.dimensions.controlCenterSliderWidth
        height: Design.Theme.dimensions.controlCenterSliderHeight
        active: panelRoot.open
        asynchronous: true
        source: panelRoot.volumeSliderSource
        onLoaded: {
            item.label = "Volume"
            item.iconName = "volume"
        }
    }
    Binding {
        target: volumeSliderModule.item
        property: "available"
        value: typeof audioManager !== "undefined" && audioManager.serverAvailable
        when: volumeSliderModule.item !== null
    }
    Binding {
        target: volumeSliderModule.item
        property: "value"
        value: typeof audioManager !== "undefined" ? audioManager.volume : 0
        when: volumeSliderModule.item !== null
    }
    Connections {
        target: volumeSliderModule.item
        function onValueRequested(nextValue) {
            if (typeof audioManager !== "undefined") audioManager.setVolume(nextValue)
        }
    }
    Rectangle {
        objectName: "controlCenterVolumeFallback"
        x: volumeSliderModule.x
        y: volumeSliderModule.y
        width: volumeSliderModule.width
        height: volumeSliderModule.height
        radius: 4
        color: Design.Theme.colors.controlCenterCard
        visible: panelRoot.open && volumeSliderModule.status === Loader.Error
        Text {
            anchors.fill: parent
            text: "Volume control unavailable"
            color: Design.Theme.colors.textSecondary
            font.family: Design.Theme.typography.family
            font.pixelSize: Design.Theme.typography.small
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Text {
        objectName: "controlCenterPanelError"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: panelFooter.top
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.bottomMargin: 2
        visible: panelRoot.open && panelRoot.feedbackMessage.length > 0
        text: panelRoot.feedbackMessage
        color: Design.Theme.colors.error
        font.family: Design.Theme.typography.family
        font.pixelSize: Design.Theme.typography.small
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
    }

    Row {
        id: panelFooter
        objectName: "controlCenterFooter"
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Design.Theme.dimensions.controlCenterFooterRightMargin
        anchors.bottomMargin: Design.Theme.dimensions.controlCenterFooterBottomMargin
        spacing: 10

        Item {
            objectName: "controlCenterEditControl"
            width: Design.Theme.dimensions.controlSize
            height: Design.Theme.dimensions.controlSize
            opacity: 0.55
            Components.PhosphorIcon {
                anchors.centerIn: parent
                name: "edit"
                iconSize: 20
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.ArrowCursor
                Accessible.role: Accessible.Button
                Accessible.name: "Edit Quick Actions"
                Accessible.description: "Quick Action editing is not available in this build."
                ToolTip.visible: containsMouse
                ToolTip.text: "Quick Action editing is not available in this build."
                ToolTip.delay: 350
                onClicked: panelRoot.feedbackMessage = "Quick Action editing is unavailable. No controls were changed."
            }
        }

        Item {
            objectName: "controlCenterSettingsControl"
            width: Design.Theme.dimensions.controlSize
            height: Design.Theme.dimensions.controlSize
            Components.PhosphorIcon {
                anchors.centerIn: parent
                name: "settings"
                iconSize: 20
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: "Wi-Fi Settings"
                ToolTip.visible: containsMouse
                ToolTip.text: "Open Wi-Fi Settings"
                ToolTip.delay: 350
                onClicked: {
                    panelRoot.closeRequested()
                    controlCenter.requestOpenSettings("wifi")
                }
            }
        }
    }
}
