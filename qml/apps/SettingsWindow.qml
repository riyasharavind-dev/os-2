import QtQuick
import "../components"

Screen {
    id: settingsWindow
    windowTitle: "Settings"
    width: 720
    height: 480
    minWidth: 520
    minHeight: 360

    property string activeSection: "update"

    onActiveSectionChanged: {
        if (settingsContent.item) {
            settingsContent.item.activeSection = activeSection
        }
    }

    Loader {
        id: settingsContent
        anchors.fill: parent
        source: "qrc:/qml/apps/SettingsWindowContent.qml"

        onLoaded: item.activeSection = settingsWindow.activeSection
        onStatusChanged: {
            if (status === Loader.Error) {
                console.error("Settings content failed to load from",
                              settingsContent.source,
                              "(Loader status:",
                              status + ")")
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: settingsContent.status === Loader.Error
        color: "#f8fafc"

        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 420)
            spacing: 10

            Text {
                width: parent.width
                text: "Settings content is unavailable"
                color: "#0f172a"
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "The Settings window is still open, but its sections could not be loaded. Check the OS shell logs for the component error."
                color: "#475569"
                font.pixelSize: 12
            }
        }
    }
}
