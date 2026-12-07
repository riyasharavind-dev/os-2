import QtQuick

/**
 * @brief Dynamic App Menu displaying installed Linux applications.
 */
Rectangle {
    id: menuRoot

    property var apps: []
    signal closeRequested()
    signal openSettingsRequested()

    readonly property var combinedApps: {
        var list = [
            { name: "Settings", iconUrl: "", exec: "", builtInId: "settings" }
        ]
        if (apps && apps.length > 0) {
            for (var i = 0; i < apps.length; ++i) {
                list.push(apps[i])
            }
        }
        return list
    }

    width: 348
    height: combinedApps.length > 0 ? Math.min(360, appGrid.implicitHeight + 36) : 110
    radius: 16

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#EBF4FAFF" }
        GradientStop { position: 1.0; color: "#D9DCECF8" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    // Prevent clicks inside the menu from bubbling to the desktop backdrop
    MouseArea {
        anchors.fill: parent
    }

    Text {
        anchors.centerIn: parent
        visible: menuRoot.combinedApps.length === 0
        text: "No applications installed"
        color: "#334155"
        font.pixelSize: 13
        font.weight: Font.Medium
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 18
        contentWidth: width
        contentHeight: appGrid.implicitHeight
        clip: true
        visible: menuRoot.combinedApps.length > 0

        Grid {
            id: appGrid
            width: parent.width
            columns: 4
            columnSpacing: 12
            rowSpacing: 14

            Repeater {
                model: menuRoot.combinedApps

                Item {
                    width: (appGrid.width - (appGrid.columns - 1) * appGrid.columnSpacing) / appGrid.columns
                    height: 70

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: itemMouse.containsMouse ? "#220f172a" : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        spacing: 6

                        // Built-in Settings gear icon
                        Canvas {
                            width: 38
                            height: 38
                            anchors.horizontalCenter: parent.horizontalCenter
                            antialiasing: true
                            visible: modelData.builtInId === "settings"

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                var cx = 19
                                var cy = 19
                                ctx.fillStyle = "#475569"
                                for (var i = 0; i < 8; ++i) {
                                    ctx.save()
                                    ctx.translate(cx, cy)
                                    ctx.rotate(i * Math.PI / 4)
                                    ctx.beginPath()
                                    ctx.roundedRect(-2.6, -14.5, 5.2, 5, 1.5, 1.5)
                                    ctx.fill()
                                    ctx.restore()
                                }
                                var grad = ctx.createLinearGradient(0, 5, 0, 33)
                                grad.addColorStop(0, "#e2e8f0")
                                grad.addColorStop(1, "#94a3b8")
                                ctx.fillStyle = grad
                                ctx.beginPath()
                                ctx.arc(cx, cy, 11, 0, Math.PI * 2, false)
                                ctx.fill()

                                ctx.fillStyle = "#334155"
                                ctx.beginPath()
                                ctx.arc(cx, cy, 4.5, 0, Math.PI * 2, false)
                                ctx.fill()
                            }
                        }

                        Rectangle {
                            width: 38
                            height: 38
                            radius: 10
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#330f172a"
                            visible: modelData.builtInId !== "settings" &&
                                     (!modelData.iconUrl || modelData.iconUrl.length === 0)

                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "A"
                                color: "#0f172a"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }
                        }

                        Image {
                            width: 38
                            height: 38
                            anchors.horizontalCenter: parent.horizontalCenter
                            source: modelData.iconUrl ? modelData.iconUrl : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: modelData.iconUrl && modelData.iconUrl.length > 0
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: modelData.name ? modelData.name : ""
                            color: "#0f172a"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.builtInId === "settings") {
                                menuRoot.openSettingsRequested()
                            } else if (modelData.exec) {
                                appRegistry.launch(modelData.exec)
                            }
                            menuRoot.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
