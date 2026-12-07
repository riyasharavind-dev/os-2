import QtQuick

Rectangle {
    id: desktopRoot
    anchors.fill: parent
    color: shellController.wallpaperBackgroundColor

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: shellController.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: false
    }

    ControlBar {
        id: controlBar
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 18
        anchors.bottomMargin: 16
    }
}
