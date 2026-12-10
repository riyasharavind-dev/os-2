import QtQuick
import QtQuick.Controls
import "../theme" as Design
import "../icons" as Icons
import "../components" as Components

Item {
    id: root

    property var wifiBackend: null
    property var radioBackend: null
    readonly property bool wifiAvailable: wifiBackend !== null
                                                && wifiBackend.serviceAvailable
                                                && wifiBackend.hardwareAvailable
    readonly property string wifiStatusMessage: wifiBackend === null
            ? "Wi-Fi controls are unavailable."
            : (!wifiBackend.serviceAvailable
               ? "NetworkManager is unavailable."
               : (!wifiBackend.hardwareAvailable
                  ? "No Wi-Fi adapter detected. Ethernet remains available."
                  : ""))

    signal feedbackRequested(string message)

    Rectangle {
        anchors.fill: parent
        radius: Design.Theme.dimensions.controlCenterCardRadius
        color: Design.Theme.colors.controlCenterCard
        border.width: Design.Theme.dimensions.borderWidth
        border.color: Design.Theme.colors.border
    }

    Grid {
        anchors.fill: parent
        columns: 2
        rows: 2
        Repeater {
            model: [
                { id: "wifi", label: "Wi-Fi", objectName: "wifiAction", icon: "wifi" },
                { id: "bluetooth", label: "Bluetooth", objectName: "bluetoothAction", icon: "bluetooth" },
                { id: "airplane", label: "Airplane Mode", objectName: "airplaneAction", icon: "airplane" },
                { id: "hotspot", label: "Hotspot", objectName: "hotspotAction", icon: "hotspot" }
            ]
            delegate: Item {
                id: actionCell
                objectName: modelData.objectName
                width: root.width / 2
                height: root.height / 2

                readonly property bool available: modelData.id === "wifi"
                        ? root.wifiAvailable
                        : (modelData.id === "bluetooth"
                           ? root.radioBackend !== null && root.radioBackend.bluetoothAvailable
                           : (modelData.id === "airplane"
                              ? root.radioBackend !== null
                                    && ((root.wifiBackend !== null
                                         && root.wifiBackend.hardwareAvailable)
                                        || root.radioBackend.bluetoothAvailable)
                              : root.wifiAvailable
                                    && root.radioBackend !== null
                                    && root.radioBackend.hotspotAvailable))
                readonly property bool active: modelData.id === "wifi"
                        ? (root.wifiBackend !== null && root.wifiBackend.enabled)
                        : (modelData.id === "bluetooth"
                           ? (root.radioBackend !== null && root.radioBackend.bluetoothEnabled)
                           : (modelData.id === "airplane"
                              ? (root.radioBackend !== null && root.radioBackend.airplaneMode)
                              : (root.radioBackend !== null && root.radioBackend.hotspotActive)))

                Rectangle {
                    anchors.centerIn: parent
                    width: Design.Theme.dimensions.controlCenterConnectivityTileWidth
                    height: Design.Theme.dimensions.controlCenterConnectivityTileHeight
                    radius: Design.Theme.dimensions.controlCenterTileRadius
                    color: actionCell.active
                           ? Design.Theme.colors.controlCenterTileActive
                           : (actionMouse.containsMouse
                              ? Design.Theme.colors.controlCenterTileHover
                              : "transparent")

                    Components.PhosphorIcon {
                        anchors.centerIn: parent
                        name: modelData.icon
                        iconSize: Design.Theme.dimensions.controlCenterConnectivityIconSize
                        opacity: actionCell.available ? 1.0 : 0.48
                    }
                }

                MouseArea {
                    id: actionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: actionCell.available ? Qt.PointingHandCursor : Qt.ArrowCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    Accessible.description: root.unavailableMessage(modelData.id)

                    ToolTip.visible: containsMouse && !actionCell.available
                    ToolTip.text: root.unavailableMessage(modelData.id)
                    ToolTip.delay: 350

                    onClicked: {
                        if (!actionCell.available) {
                            root.feedbackRequested(root.unavailableMessage(modelData.id))
                            return
                        }
                        if (modelData.id === "wifi") {
                            root.wifiBackend.setWifiEnabled(!root.wifiBackend.enabled)
                        } else if (modelData.id === "bluetooth") {
                            root.radioBackend.setBluetoothEnabled(!root.radioBackend.bluetoothEnabled)
                        } else if (modelData.id === "airplane") {
                            root.radioBackend.setAirplaneMode(!root.radioBackend.airplaneMode)
                        } else {
                            root.radioBackend.setHotspotActive(!root.radioBackend.hotspotActive)
                        }
                    }
                }
            }
        }
    }

    function unavailableMessage(id) {
        if (id === "wifi") {
            return wifiStatusMessage
        }
        if (id === "bluetooth") {
            return radioBackend !== null && radioBackend.bluetoothAvailable
                    ? "Bluetooth is available."
                    : "No Bluetooth adapter detected."
        }
        if (id === "airplane") {
            return radioBackend !== null
                    && ((wifiBackend !== null && wifiBackend.hardwareAvailable)
                        || radioBackend.bluetoothAvailable)
                    ? "Airplane Mode controls the available wireless radios."
                    : "No wireless radios are available."
        }
        return wifiStatusMessage.length > 0
                ? wifiStatusMessage
                : "Hotspot is unavailable on this adapter."
    }
}
