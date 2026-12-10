import QtQuick
import "../theme" as Design
import "../components"

Item {
    id: root
    objectName: "runningApplicationsSection"

    property var runningWindows: []
    signal windowClicked(int windowId)

    implicitHeight: Design.Theme.dimensions.bottomBarHeight
    implicitWidth: applicationsRow.implicitWidth

    Row {
        id: applicationsRow
        anchors.centerIn: parent
        spacing: Design.Theme.spacing.xSmall

        Repeater {
            model: root.runningWindows

            Item {
                width: 32
                height: 36
                readonly property bool focused:
                    Boolean(modelData.active) && !Boolean(modelData.minimized)

                Rectangle {
                    anchors.centerIn: parent
                    width: 30
                    height: 30
                    radius: Design.Theme.dimensions.cornerSmall + 2
                    color: parent.focused
                           ? Design.Theme.colors.surfaceSelected
                           : (hoverArea.containsMouse
                              ? Design.Theme.colors.surfaceHover : "transparent")
                }

                Image {
                    id: appIcon
                    width: 20
                    height: 20
                    anchors.centerIn: parent
                    source: modelData.iconUrl ? modelData.iconUrl : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    visible: modelData.iconUrl && modelData.iconUrl.length > 0
                             && status === Image.Ready
                }

                PhosphorIcon {
                    anchors.centerIn: parent
                    name: "application"
                    iconSize: 20
                    visible: !modelData.iconUrl || modelData.iconUrl.length === 0
                             || appIcon.status === Image.Error
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 1
                    width: parent.focused ? 10 : 4
                    height: 3
                    radius: 1.5
                    color: parent.focused
                           ? Design.Theme.colors.accent : Design.Theme.colors.disabled
                }

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.windowClicked(modelData.windowId)
                }
            }
        }
    }
}