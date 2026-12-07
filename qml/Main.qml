import QtQuick
import QtQuick.Window

Window {
    id: root
    visible: true
    visibility: Window.FullScreen
    width: 1280
    height: 720
    color: "#0b0f17"
    title: shellController.osName

    Loader {
        id: screenLoader
        anchors.fill: parent
        opacity: 1.0

        source: {
            if (shellController.stage === "boot") {
                return "qrc:/qml/boot/BootScreen.qml"
            }
            if (shellController.stage === "login") {
                return "qrc:/qml/login/LoginScreen.qml"
            }
            return "qrc:/qml/desktop/DesktopScreen.qml"
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 280
                easing.type: Easing.InOutQuad
            }
        }
    }
}
