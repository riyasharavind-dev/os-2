import QtQuick

/**
 * @brief Full-screen Launchpad-style App Menu displaying dynamically discovered applications.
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

    radius: 24

    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#EBEEF6FF" }
        GradientStop { position: 1.0; color: "#D6D8E8FA" }
    }

    border.width: 1
    border.color: "#B3FFFFFF"

    // Subtle outer border for separation against any wallpaper
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: parent.radius + 1
        color: "transparent"
        border.width: 1
        border.color: "#280f172a"
        z: -1
    }

    // Consume clicks inside the launcher panel
    MouseArea {
        anchors.fill: parent
    }

    Text {
        id: headerTitle
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: 24
        anchors.leftMargin: 32
        text: "Applications"
        color: "#0f172a"
        font.pixelSize: 18
        font.weight: Font.DemiBold
    }

    Flickable {
        id: gridArea
        anchors.top: headerTitle.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: 20
        anchors.leftMargin: 32
        anchors.rightMargin: 32
        anchors.bottomMargin: 28
        contentWidth: width
        contentHeight: appGrid.implicitHeight
        clip: true

        readonly property int targetCellWidth: 144
        readonly property int colGap: 20
        readonly property int cols: Math.max(3, Math.floor((width + colGap) / (targetCellWidth + colGap)))

        Grid {
            id: appGrid
            width: parent.width
            columns: gridArea.cols
            columnSpacing: gridArea.colGap
            rowSpacing: 24

            Repeater {
                model: menuRoot.combinedApps

                Item {
                    width: (appGrid.width - (appGrid.columns - 1) * appGrid.columnSpacing) / appGrid.columns
                    height: 112

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: itemMouse.containsMouse ? "#220f172a" : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 12
                        spacing: 10

                        // Built-in Settings gear icon (64x64)
                        Canvas {
                            width: 64
                            height: 64
                            anchors.horizontalCenter: parent.horizontalCenter
                            antialiasing: true
                            visible: modelData.builtInId === "settings"

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                var cx = 32
                                var cy = 32
                                ctx.fillStyle = "#475569"
                                for (var i = 0; i < 8; ++i) {
                                    ctx.save()
                                    ctx.translate(cx, cy)
                                    ctx.rotate(i * Math.PI / 4)
                                    ctx.beginPath()
                                    ctx.roundedRect(-4.2, -24.5, 8.4, 8.5, 2.5, 2.5)
                                    ctx.fill()
                                    ctx.restore()
                                }
                                var grad = ctx.createLinearGradient(0, 8, 0, 56)
                                grad.addColorStop(0, "#f1f5f9")
                                grad.addColorStop(1, "#94a3b8")
                                ctx.fillStyle = grad
                                ctx.beginPath()
                                ctx.arc(cx, cy, 18.5, 0, Math.PI * 2, false)
                                ctx.fill()

                                ctx.fillStyle = "#334155"
                                ctx.beginPath()
                                ctx.arc(cx, cy, 7.5, 0, Math.PI * 2, false)
                                ctx.fill()
                            }
                        }

                        // Fallback monogram tile for apps without a raster icon
                        Rectangle {
                            width: 64
                            height: 64
                            radius: 16
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#2B0f172a"
                            visible: modelData.builtInId !== "settings" &&
                                     (!modelData.iconUrl || modelData.iconUrl.length === 0)

                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "A"
                                color: "#0f172a"
                                font.pixelSize: 24
                                font.weight: Font.DemiBold
                            }
                        }

                        // Installed application icon
                        Image {
                            width: 64
                            height: 64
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
                            font.pixelSize: 13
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
