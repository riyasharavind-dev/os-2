import QtQuick

Rectangle {
    id: desktopRoot
    anchors.fill: parent
    color: shellController.wallpaperBackgroundColor
    focus: true

    property bool appMenuOpen: false

    Keys.onEscapePressed: {
        if (appMenuOpen) {
            appMenuOpen = false
        }
    }

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: shellController.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: false
    }

    // Dismiss App Menu when clicking anywhere on the wallpaper
    MouseArea {
        anchors.fill: parent
        enabled: desktopRoot.appMenuOpen
        onClicked: desktopRoot.appMenuOpen = false
    }

    AppMenu {
        id: appMenu
        visible: desktopRoot.appMenuOpen
        apps: shellController.desktopApps
        anchors.left: launcherButton.left
        anchors.bottom: launcherButton.top
        anchors.bottomMargin: 10
        onCloseRequested: desktopRoot.appMenuOpen = false
    }

    LauncherButton {
        id: launcherButton
        active: desktopRoot.appMenuOpen
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 18
        anchors.bottomMargin: 16
        onToggled: desktopRoot.appMenuOpen = !desktopRoot.appMenuOpen
    }

    ControlBar {
        id: controlBar
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 18
        anchors.bottomMargin: 16
    }
}
