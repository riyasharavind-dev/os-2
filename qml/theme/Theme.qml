pragma Singleton
import QtQuick

QtObject {
    property string mode: "dark"
    onModeChanged: {
        if (mode !== "dark" && mode !== "light") {
            mode = "dark"
        }
    }

    readonly property var darkColors: ({
        background: "#101114",
        barBackground: "#E6080808",
        surface: "#1c1d21",
        surfaceHover: "#26ffffff",
        surfaceSelected: "#33ffffff",
        textPrimary: "#f8fafc",
        textSecondary: "#cbd5e1",
        accent: "#60a5fa",
        indicatorTrack: "#88f8fafc",
        border: "#33ffffff",
        disabled: "#64748b",
        error: "#f87171"
    })
    readonly property var lightColors: ({
        background: "#f8fafc",
        barBackground: "#F2ffffff",
        surface: "#ffffff",
        surfaceHover: "#1a0f172a",
        surfaceSelected: "#260f172a",
        textPrimary: "#0f172a",
        textSecondary: "#475569",
        accent: "#2563eb",
        indicatorTrack: "#880f172a",
        border: "#330f172a",
        disabled: "#94a3b8",
        error: "#b91c1c"
    })
    readonly property var colors: mode === "light" ? lightColors : darkColors

    readonly property var spacing: ({
        none: 0, xSmall: 4, small: 8, medium: 12, large: 16, xLarge: 24
    })
    readonly property var typography: ({
        family: "Sans Serif",
        small: 11,
        body: 13,
        title: 16,
        regular: Font.Normal,
        medium: Font.Medium,
        semibold: Font.DemiBold
    })
    readonly property var dimensions: ({
        bottomBarHeight: 49,
        iconSmall: 16,
        iconMedium: 20,
        controlSize: 28,
        cornerSmall: 6,
        borderWidth: 1
    })
    readonly property var effects: ({
        hoverDuration: 100,
        pressDuration: 70,
        overlayOpacity: 0.90,
        shadowOpacity: 0.18
    })

    function setMode(requested) {
        mode = requested === "light" ? "light" : "dark"
    }
}