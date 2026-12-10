pragma Singleton
import QtQuick

QtObject {
    readonly property var names: ({
        launcher: "dots-nine",
        controls: "sliders-horizontal",
        notifications: "bell",
        application: "question-mark",
        unknown: "question-mark"
    })

    function source(name, requestedWeight, requestedMode) {
        var knownName = Object.prototype.hasOwnProperty.call(names, name) ? name : "unknown"
        var weight = requestedWeight === "fill"
                && knownName !== "unknown"
                && knownName !== "application" ? "fill" : "regular"
        var mode = requestedMode === "light" ? "light" : "dark"
        return "qrc:/assets/phosphor/" + weight + "/" + mode + "/"
                + names[knownName] + ".svg"
    }
}