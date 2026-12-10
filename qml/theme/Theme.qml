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
        error: "#f87171",
        controlCenterPanel: "#80000000",
        controlCenterCard: "#a6000000",
        controlCenterTile: "#9c000000",
        controlCenterTileHover: "#bdffffff",
        controlCenterTileActive: "#334285f4",
        controlCenterSliderTrack: "#d9ffffff",
        controlCenterSliderFill: "#f8fafc"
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
        error: "#b91c1c",
        controlCenterPanel: "#e6f8fafc",
        controlCenterCard: "#d9ffffff",
        controlCenterTile: "#dbe3ee",
        controlCenterTileHover: "#cbd5e1",
        controlCenterTileActive: "#bfdbfe",
        controlCenterSliderTrack: "#b80f172a",
        controlCenterSliderFill: "#0f172a"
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
        controlCenterWidth: 279,
        controlCenterHeight: 454,
        controlCenterPanelRadius: 12,
        controlCenterCardRadius: 12,
        controlCenterTileSize: 50,
        controlCenterTileRadius: 8,
        borderWidth: 1,
        controlCenterRightMargin: 9,
        controlCenterBottomMargin: 59,
        controlCenterCardX: 14,
        controlCenterCardY: 12,
        controlCenterCardWidth: 117,
        controlCenterCardHeight: 100,
        controlCenterCardGap: 17,
        controlCenterGridX: 19,
        controlCenterGridY: 126,
        controlCenterGridColumnGap: 17,
        controlCenterGridRowGap: 14,
        controlCenterStatusX: 19,
        controlCenterStatusY: 306,
        controlCenterStatusWidth: 251,
        controlCenterStatusHeight: 20,
        controlCenterSliderX: 20,
        controlCenterSliderWidth: 250,
        controlCenterSliderHeight: 22,
        controlCenterBrightnessY: 332,
        controlCenterVolumeY: 365,
        controlCenterFooterRightMargin: 8,
        controlCenterFooterBottomMargin: 6,
        controlCenterFallbackHeight: 96,
        controlCenterConnectivityTileWidth: 50,
        controlCenterConnectivityTileHeight: 44,
        controlCenterConnectivityIconSize: 22
    })
    readonly property var effects: ({
        hoverDuration: 100,
        pressDuration: 70,
        controlCenterTransitionDuration: 120,
        overlayOpacity: 0.90,
        shadowOpacity: 0.18
    })

    function setMode(requested) {
        mode = requested === "light" ? "light" : "dark"
    }
}
