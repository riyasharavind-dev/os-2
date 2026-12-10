import QtQuick
import "../theme" as Design

Rectangle {
    id: root
    objectName: "unifiedBottomBar"

    property var runningWindows: []
    property bool launcherActive: false
    property bool controlsActive: false
    property bool hasUnreadNotifications: false
    readonly property int barHeight: Design.Theme.dimensions.bottomBarHeight

    signal launcherClicked()
    signal windowClicked(int windowId)
    signal controlsClicked()
    signal batteryClicked()
    signal bellClicked()

    function restartSection(name) {
        var section = name === "launcher" ? launcherLoader
                    : name === "applications" ? applicationsLoader
                    : name === "status" ? statusLoader : null
        if (!section) {
            console.warn("Unknown bottom bar section:", name)
            return
        }
        section.active = false
        section.active = true
    }

    implicitWidth: 1024
    implicitHeight: barHeight
    height: barHeight
    color: Design.Theme.colors.barBackground

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Design.Theme.colors.border
    }

    Loader {
        id: launcherLoader
        objectName: "launcherModule"
        x: 12
        width: 48
        height: parent.height
        anchors.verticalCenter: parent.verticalCenter
        asynchronous: true
        source: "qrc:/qml/desktop/LauncherSection.qml"

        onStatusChanged: {
            if (status === Loader.Error) {
                console.error("Launcher section failed:", source)
            }
        }
    }

    Text {
        visible: launcherLoader.status === Loader.Error
        x: 12
        width: 120
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        text: "Launcher unavailable"
        color: Design.Theme.colors.error
        font.pixelSize: Design.Theme.typography.small
    }

    Loader {
        id: applicationsLoader
        objectName: "runningApplicationsModule"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: item ? item.implicitWidth : 0
        height: parent.height
        asynchronous: true
        source: "qrc:/qml/desktop/RunningApplicationsSection.qml"

        onLoaded: item.runningWindows = root.runningWindows
        onStatusChanged: {
            if (status === Loader.Error) {
                console.error("Running applications section failed:", source)
            }
        }
    }

    Text {
        visible: applicationsLoader.status === Loader.Error
        anchors.horizontalCenter: parent.horizontalCenter
        width: 150
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        text: "Running apps unavailable"
        color: Design.Theme.colors.error
        font.pixelSize: Design.Theme.typography.small
    }

    Loader {
        id: statusLoader
        objectName: "statusModule"
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 320
        height: parent.height
        asynchronous: true
        source: "qrc:/qml/desktop/ControlBar.qml"

        onLoaded: {
            item.hasUnreadNotifications = root.hasUnreadNotifications
            item.controlsActive = root.controlsActive
        }
        onStatusChanged: {
            if (status === Loader.Error) {
                console.error("Status section failed:", source)
            }
        }
    }

    Text {
        visible: statusLoader.status === Loader.Error
        anchors.right: parent.right
        anchors.rightMargin: Design.Theme.spacing.medium
        width: 160
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignRight
        text: "System status unavailable"
        color: Design.Theme.colors.error
        font.pixelSize: Design.Theme.typography.small
    }

    Connections {
        target: launcherLoader.item
        ignoreUnknownSignals: true
        function onClicked() {
            root.launcherClicked()
        }
    }

    Connections {
        target: applicationsLoader.item
        ignoreUnknownSignals: true
        function onWindowClicked(windowId) {
            root.windowClicked(windowId)
        }
    }

    Connections {
        target: statusLoader.item
        ignoreUnknownSignals: true
        function onControlsClicked() {
            root.controlsClicked()
        }
        function onBatteryClicked() {
            root.batteryClicked()
        }
        function onBellClicked() {
            root.bellClicked()
        }
    }

    onRunningWindowsChanged: {
        if (applicationsLoader.item) {
            applicationsLoader.item.runningWindows = runningWindows
        }
    }
    onLauncherActiveChanged: {
        if (launcherLoader.item) {
            launcherLoader.item.active = launcherActive
        }
    }
    onControlsActiveChanged: {
        if (statusLoader.item) {
            statusLoader.item.controlsActive = controlsActive
        }
    }
    onHasUnreadNotificationsChanged: {
        if (statusLoader.item) {
            statusLoader.item.hasUnreadNotifications = hasUnreadNotifications
        }
    }

    Component.onCompleted: {
        if (launcherLoader.item) {
            launcherLoader.item.active = launcherActive
        }
        if (applicationsLoader.item) {
            applicationsLoader.item.runningWindows = runningWindows
        }
    }
}