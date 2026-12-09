import QtQuick
import QtQuick.Window

Window {
    width: 980
    height: 640
    visible: true
    title: "System Monitor"

    SystemMonitorWindow {
        anchors.fill: parent
        windowTitle: "System Monitor"
        onCloseRequested: Qt.quit()
    }
}
