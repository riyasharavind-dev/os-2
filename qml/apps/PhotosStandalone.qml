import QtQuick
import QtQuick.Window

Window {
    width: 980
    height: 640
    visible: true
    title: "Photos"
    color: "#0f172a"

    PhotosWindow {
        anchors.fill: parent
        onCloseRequested: Qt.quit()
    }
}
