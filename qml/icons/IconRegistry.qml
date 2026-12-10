pragma Singleton
import QtQuick

QtObject {
    readonly property var names: ({
        launcher: "dots-nine",
        controls: "sliders-horizontal",
        notifications: "bell",
        wifi: "wifi-high",
        bluetooth: "bluetooth",
        airplane: "airplane",
        hotspot: "broadcast",
        media: "music-note",
        brightness: "sun",
        volume: "speaker-high",
        edit: "pencil-simple",
        settings: "gear",
        powerMode: "rocket-launch",
        nightLight: "eye",
        darkMode: "moon",
        battery: "battery-full",
        screenshot: "camera",
        application: "question-mark",
        unknown: "question-mark"
    })

    function source(name, requestedWeight, requestedMode) {
        var knownName = Object.prototype.hasOwnProperty.call(names, name) ? name : "unknown"
        var supportsFill = knownName === "launcher"
                || knownName === "controls"
                || knownName === "notifications"
        var weight = requestedWeight === "fill" && supportsFill ? "fill" : "regular"
        var mode = requestedMode === "light" ? "light" : "dark"
        return "qrc:/assets/phosphor/" + weight + "/" + mode + "/"
                + names[knownName] + ".svg"
    }
}
