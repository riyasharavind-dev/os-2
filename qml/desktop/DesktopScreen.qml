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
}
