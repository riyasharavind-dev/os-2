import QtQuick
import "../components"

/**
 * @brief Native OS System Monitor, Performance Analyzer & Diagnostics Utility
 *        built on the reusable Screen window component.
 */
Screen {
    id: sysMonRoot
    width: 980
    height: 640
    minWidth: 720
    minHeight: 460
    windowTitle: "System Monitor"

    property bool darkTheme: (typeof controlCenter !== "undefined" && controlCenter.darkMode)
    readonly property color bgBase: darkTheme ? "#0f172a" : "#f8fafc"
    readonly property color bgSurface: darkTheme ? "#1e293b" : "#ffffff"
    readonly property color bgSidebar: darkTheme ? "#162032" : "#f1f5f9"
    readonly property color bgMuted: darkTheme ? "#0b1220" : "#eef2f6"
    readonly property color borderClr: darkTheme ? "#334155" : "#e2e8f0"
    readonly property color textPrimary: darkTheme ? "#f8fafc" : "#0f172a"
    readonly property color textSecondary: darkTheme ? "#94a3b8" : "#64748b"
    readonly property color accentClr: "#0078d4"
    readonly property color okClr: "#16a34a"
    readonly property color warnClr: "#d97706"
    readonly property color errClr: "#dc2626"

    property int confirmPid: -1
    property string confirmName: ""
    property bool confirmForce: false
    property bool confirmModalOpen: false
    property bool detailModalOpen: false
    property bool logModalOpen: false
    property string logModalTitle: ""
    property string compareBaselineId: ""
    property string compareCurrentId: ""

    Component.onCompleted: {
        systemMonitorController.active = true
    }

    Component.onDestruction: {
        systemMonitorController.active = false
    }

    function severityColor(sev) {
        if (sev === "Critical" || sev === "High") return errClr
        if (sev === "Medium") return warnClr
        if (sev === "Low") return "#2563eb"
        return textSecondary
    }

    Rectangle {
        anchors.fill: parent
        color: bgBase

        Row {
            anchors.fill: parent

            // Left Navigation Sidebar
            Rectangle {
                width: 196
                height: parent.height
                color: bgSidebar

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    height: parent.height
                    color: borderClr
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Text {
                        text: "SYSTEM MONITOR"
                        color: textSecondary
                        font.pixelSize: 11
                        font.bold: true
                        leftPadding: 8
                        bottomPadding: 4
                    }

                    Repeater {
                        model: [
                            { id: "overview", label: "Overview" },
                            { id: "processes", label: "Processes" },
                            { id: "performance", label: "Performance" },
                            { id: "audit", label: "System Audit" },
                            { id: "services", label: "Startup & Services" },
                            { id: "reports", label: "Audit Reports" },
                            { id: "settings", label: "Settings" }
                        ]
                        delegate: Rectangle {
                            width: parent.width
                            height: 36
                            radius: 8
                            readonly property bool selected: systemMonitorController.activeSection === modelData.id
                            color: selected ? (darkTheme ? "#1d4ed8" : "#dbeafe")
                                            : (navArea.containsMouse ? (darkTheme ? "#1e293b" : "#e2e8f0") : "transparent")

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                spacing: 8

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: selected ? accentClr : textSecondary
                                }

                                Text {
                                    text: modelData.label
                                    color: selected ? (darkTheme ? "#ffffff" : "#1d4ed8") : textPrimary
                                    font.pixelSize: 13
                                    font.bold: selected
                                }
                            }

                            MouseArea {
                                id: navArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: systemMonitorController.activeSection = modelData.id
                            }
                        }
                    }

                    Item { width: 1; height: 12 }

                    // Live status summary box
                    Rectangle {
                        width: parent.width
                        height: 86
                        radius: 8
                        color: bgSurface
                        border.color: borderClr
                        border.width: 1

                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            Text {
                                text: "Live Telemetry"
                                color: textSecondary
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Text {
                                text: "CPU: " + (systemMonitorController.cpuInfo.usageAvailable
                                                 ? (systemMonitorController.cpuInfo.usagePercent + "%")
                                                 : "Sampling...")
                                color: textPrimary
                                font.pixelSize: 12
                            }
                            Text {
                                text: "RAM: " + (systemMonitorController.memoryInfo.available
                                                 ? (systemMonitorController.memoryInfo.usagePercent + "%")
                                                 : "Unavailable")
                                color: textPrimary
                                font.pixelSize: 12
                            }
                            Text {
                                text: systemMonitorController.paused ? "Graphs: Paused" : ("Interval: " + (systemMonitorController.updateIntervalMs / 1000) + "s")
                                color: systemMonitorController.paused ? warnClr : textSecondary
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            // Main Content Area
            Item {
                width: parent.width - 196
                height: parent.height

                // Action Status Banner (if any)
                Rectangle {
                    id: actionBanner
                    visible: systemMonitorController.lastActionMessage.length > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    height: visible ? 34 : 0
                    radius: 6
                    color: systemMonitorController.lastActionSuccess
                           ? (darkTheme ? "#14532d" : "#dcfce7")
                           : (darkTheme ? "#7f1d1d" : "#fee2e2")
                    border.color: systemMonitorController.lastActionSuccess ? okClr : errClr
                    border.width: 1
                    z: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        elide: Text.ElideRight
                        text: systemMonitorController.lastActionMessage
                        color: systemMonitorController.lastActionSuccess
                               ? (darkTheme ? "#bbf7d0" : "#166534")
                               : (darkTheme ? "#fecaca" : "#991b1b")
                        font.pixelSize: 12
                    }
                }

                // 1. OVERVIEW SECTION
                Flickable {
                    visible: systemMonitorController.activeSection === "overview"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    contentHeight: overviewCol.height
                    clip: true

                    Column {
                        id: overviewCol
                        width: parent.width
                        spacing: 14

                        Row {
                            width: parent.width
                            Text {
                                text: "System Overview"
                                color: textPrimary
                                font.pixelSize: 18
                                font.bold: true
                                width: parent.width - 90
                            }
                            Rectangle {
                                width: 84
                                height: 30
                                radius: 6
                                color: accentClr
                                Text {
                                    anchors.centerIn: parent
                                    text: "Refresh"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: systemMonitorController.refreshNow()
                                }
                            }
                        }

                        // CPU & Memory Row
                        Row {
                            width: parent.width
                            spacing: 12

                            // CPU Card
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 188
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 6

                                    Text {
                                        text: "CPU"
                                        color: textSecondary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        text: systemMonitorController.cpuInfo.usageAvailable
                                              ? (systemMonitorController.cpuInfo.usagePercent + "%")
                                              : "Sampling..."
                                        color: textPrimary
                                        font.pixelSize: 24
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Model: " + (systemMonitorController.cpuInfo.model || "Unavailable")
                                        color: textPrimary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Cores: " + (systemMonitorController.cpuInfo.logicalCores || 1) +
                                              "  |  Freq: " + (systemMonitorController.cpuInfo.frequencyText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Load Avg: " + (systemMonitorController.cpuInfo.loadText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Temperature: " + (systemMonitorController.cpuInfo.temperatureText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            // Memory Card
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 188
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 6

                                    Text {
                                        text: "MEMORY (RAM & SWAP)"
                                        color: textSecondary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        text: systemMonitorController.memoryInfo.available
                                              ? (systemMonitorController.memoryInfo.usagePercent + "% Used")
                                              : "Unavailable"
                                        color: textPrimary
                                        font.pixelSize: 24
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Actual Used: " + (systemMonitorController.memoryInfo.usedText || "Unavailable") +
                                              " / " + (systemMonitorController.memoryInfo.totalText || "Unavailable")
                                        color: textPrimary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Available: " + (systemMonitorController.memoryInfo.availableText || "Unavailable") +
                                              "  |  Cache: " + (systemMonitorController.memoryInfo.cachedText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Swap: " + (systemMonitorController.memoryInfo.swapText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Pressure (PSI): " + (systemMonitorController.memoryInfo.pressureText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                }
                            }
                        }

                        // Graphics & Storage Row
                        Row {
                            width: parent.width
                            spacing: 12

                            // Graphics Card
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 176
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 6

                                    Text {
                                        text: "GRAPHICS & DISPLAY"
                                        color: textSecondary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: systemMonitorController.graphicsInfo.deviceName || "Unavailable"
                                        color: textPrimary
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Driver: " + (systemMonitorController.graphicsInfo.driver || "Unavailable") +
                                              "  |  Backend: " + (systemMonitorController.graphicsInfo.backend || "eglfs")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Renderer: " + (systemMonitorController.graphicsInfo.renderer || "Unavailable")
                                        color: systemMonitorController.graphicsInfo.softwareRendering ? warnClr : okClr
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "VRAM: " + (systemMonitorController.graphicsInfo.vramText || "Unavailable") +
                                              "  |  GPU%: " + (systemMonitorController.graphicsInfo.utilizationText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        text: systemMonitorController.graphicsInfo.limitations || ""
                                        color: textSecondary
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            // Storage Card
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 176
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 6

                                    Text {
                                        text: "STORAGE"
                                        color: textSecondary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Root (/): " + (systemMonitorController.storageInfo.rootUsedText || "Unavailable") +
                                              " / " + (systemMonitorController.storageInfo.rootTotalText || "Unavailable")
                                        color: textPrimary
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Free: " + (systemMonitorController.storageInfo.rootAvailableText || "Unavailable") +
                                              " (" + (systemMonitorController.storageInfo.rootFilesystem || "Unavailable") + ")"
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Read: " + (systemMonitorController.storageInfo.readRateText || "Unavailable") +
                                              "  |  Write: " + (systemMonitorController.storageInfo.writeRateText || "Unavailable")
                                        color: textPrimary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Health: " + (systemMonitorController.storageInfo.healthText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }

                        // Network & System Info Row
                        Row {
                            width: parent.width
                            spacing: 12

                            // Network Card
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 164
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 6

                                    Text {
                                        text: "NETWORK"
                                        color: textSecondary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Down: " + (systemMonitorController.networkInfo.downRateText || "0 B/s") +
                                              "  |  Up: " + (systemMonitorController.networkInfo.upRateText || "0 B/s")
                                        color: textPrimary
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Session Total: Rx " + (systemMonitorController.networkInfo.totalRxText || "0 B") +
                                              " / Tx " + (systemMonitorController.networkInfo.totalTxText || "0 B")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Repeater {
                                        model: systemMonitorController.networkInfo.interfaces || []
                                        delegate: Text {
                                            width: parent.width
                                            elide: Text.ElideRight
                                            text: modelData.name + " [" + modelData.statusText + "] " + modelData.ipAddress
                                            color: modelData.connected ? okClr : textSecondary
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }

                            // System Info Card
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 164
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 5

                                    Text {
                                        text: "SYSTEM INFORMATION"
                                        color: textSecondary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "OS: " + (systemMonitorController.systemInfo.osVersion || "Unavailable")
                                        color: textPrimary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Kernel: " + (systemMonitorController.systemInfo.kernelVersion || "Unavailable") +
                                              " (" + (systemMonitorController.systemInfo.architecture || "") + ")"
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Host: " + (systemMonitorController.systemInfo.hostname || "Unavailable") +
                                              "  |  User: " + (systemMonitorController.systemInfo.activeUser || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Uptime: " + (systemMonitorController.systemInfo.uptimeText || "Unavailable")
                                        color: textPrimary
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Boot Time: " + (systemMonitorController.systemInfo.bootTimeText || "Unavailable")
                                        color: textSecondary
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. PROCESSES SECTION
                Column {
                    visible: systemMonitorController.activeSection === "processes"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    spacing: 10

                    Row {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: "Processes (" + systemMonitorController.processCount + ")"
                            color: textPrimary
                            font.pixelSize: 18
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Item { width: 12; height: 1 }

                        Repeater {
                            model: [
                                { id: "all", label: "All" },
                                { id: "user", label: "My User" },
                                { id: "apps", label: "OS Apps" },
                                { id: "services", label: "Services" }
                            ]
                            delegate: Rectangle {
                                height: 28
                                width: filterLbl.implicitWidth + 18
                                radius: 14
                                color: systemMonitorController.processFilter === modelData.id ? accentClr : bgSurface
                                border.color: borderClr
                                border.width: 1
                                Text {
                                    id: filterLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: systemMonitorController.processFilter === modelData.id ? "#ffffff" : textPrimary
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: systemMonitorController.processFilter = modelData.id
                                }
                            }
                        }

                        Item { width: 1; height: 1 }

                        Rectangle {
                            width: 190
                            height: 28
                            radius: 6
                            color: bgSurface
                            border.color: borderClr
                            border.width: 1

                            TextInput {
                                anchors.fill: parent
                                anchors.margins: 6
                                color: textPrimary
                                font.pixelSize: 12
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                text: systemMonitorController.processSearch
                                onTextChanged: systemMonitorController.processSearch = text

                                Text {
                                    visible: parent.text.length === 0
                                    text: "Search name, PID, user..."
                                    color: textSecondary
                                    font.pixelSize: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    // Table Header
                    Rectangle {
                        width: parent.width
                        height: 32
                        radius: 6
                        color: bgSidebar
                        border.color: borderClr
                        border.width: 1

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10

                            Repeater {
                                model: [
                                    { key: "name", label: "Process", w: 200 },
                                    { key: "pid", label: "PID", w: 66 },
                                    { key: "user", label: "User", w: 86 },
                                    { key: "cpu", label: "CPU %", w: 72 },
                                    { key: "memory", label: "Memory", w: 94 },
                                    { key: "state", label: "State", w: 84 }
                                ]
                                delegate: Item {
                                    width: modelData.w
                                    height: parent.height
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label + (systemMonitorController.processSortBy === modelData.key
                                                                 ? (systemMonitorController.processSortDesc ? " ▼" : " ▲") : "")
                                        color: textPrimary
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (modelData.key !== "state") systemMonitorController.processSortBy = modelData.key
                                    }
                                }
                            }
                            Item {
                                width: parent.width - 602
                                height: parent.height
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Actions"
                                    color: textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }
                        }
                    }

                    // Process ListView
                    ListView {
                        width: parent.width
                        height: parent.height - 84
                        clip: true
                        model: systemMonitorController.processes
                        spacing: 4
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 36
                            radius: 6
                            color: bgSurface
                            border.color: borderClr
                            border.width: 1

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10

                                Item {
                                    width: 200; height: parent.height
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            width: 192
                                            elide: Text.ElideRight
                                            text: modelData.name + (modelData.protectedProcess ? " [Protected]" : "")
                                            color: textPrimary
                                            font.pixelSize: 12
                                            font.bold: modelData.protectedProcess
                                        }
                                        Text {
                                            width: 192
                                            elide: Text.ElideRight
                                            text: modelData.appGroup
                                            color: textSecondary
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                                Text { width: 66; height: parent.height; verticalAlignment: Text.AlignVCenter; text: modelData.pid; color: textSecondary; font.pixelSize: 12 }
                                Text { width: 86; height: parent.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: modelData.user; color: textSecondary; font.pixelSize: 12 }
                                Text { width: 72; height: parent.height; verticalAlignment: Text.AlignVCenter; text: modelData.cpuPercent + "%"; color: textPrimary; font.pixelSize: 12 }
                                Text { width: 94; height: parent.height; verticalAlignment: Text.AlignVCenter; text: modelData.memoryText; color: textPrimary; font.pixelSize: 12 }
                                Text { width: 84; height: parent.height; verticalAlignment: Text.AlignVCenter; text: modelData.state; color: textSecondary; font.pixelSize: 12 }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    Rectangle {
                                        width: 54; height: 24; radius: 4
                                        color: bgSidebar; border.color: borderClr; border.width: 1
                                        Text { anchors.centerIn: parent; text: "Details"; color: textPrimary; font.pixelSize: 11 }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                systemMonitorController.inspectProcess(modelData.pid)
                                                sysMonRoot.detailModalOpen = true
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: 44; height: 24; radius: 4
                                        visible: !modelData.protectedProcess
                                        color: darkTheme ? "#78350f" : "#fef3c7"
                                        border.color: warnClr; border.width: 1
                                        Text { anchors.centerIn: parent; text: "End"; color: darkTheme ? "#fde68a" : "#92400e"; font.pixelSize: 11 }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                sysMonRoot.confirmPid = modelData.pid
                                                sysMonRoot.confirmName = modelData.name
                                                sysMonRoot.confirmForce = false
                                                sysMonRoot.confirmModalOpen = true
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: 44; height: 24; radius: 4
                                        visible: !modelData.protectedProcess
                                        color: darkTheme ? "#7f1d1d" : "#fee2e2"
                                        border.color: errClr; border.width: 1
                                        Text { anchors.centerIn: parent; text: "Kill"; color: darkTheme ? "#fecaca" : "#991b1b"; font.pixelSize: 11 }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                sysMonRoot.confirmPid = modelData.pid
                                                sysMonRoot.confirmName = modelData.name
                                                sysMonRoot.confirmForce = true
                                                sysMonRoot.confirmModalOpen = true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. PERFORMANCE SECTION
                Flickable {
                    visible: systemMonitorController.activeSection === "performance"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    contentHeight: perfCol.height
                    clip: true

                    Column {
                        id: perfCol
                        width: parent.width
                        spacing: 12

                        Row {
                            width: parent.width
                            spacing: 10
                            Text {
                                text: "Real-Time Performance"
                                color: textPrimary
                                font.pixelSize: 18
                                font.bold: true
                                width: parent.width - 210
                            }
                            Rectangle {
                                width: 96; height: 28; radius: 6
                                color: systemMonitorController.paused ? okClr : warnClr
                                Text {
                                    anchors.centerIn: parent
                                    text: systemMonitorController.paused ? "Resume" : "Pause"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: systemMonitorController.paused = !systemMonitorController.paused
                                }
                            }
                            Rectangle {
                                width: 96; height: 28; radius: 6
                                color: bgSurface; border.color: borderClr; border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Clear"
                                    color: textPrimary
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: systemMonitorController.clearHistory()
                                }
                            }
                        }

                        // CPU Graph
                        Rectangle {
                            width: parent.width
                            height: 150
                            radius: 10
                            color: bgSurface
                            border.color: borderClr
                            border.width: 1

                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                Row {
                                    width: parent.width
                                    Text { text: "CPU Utilization (%)"; color: textPrimary; font.pixelSize: 13; font.bold: true; width: parent.width - 80 }
                                    Text { text: (systemMonitorController.cpuInfo.usagePercent || 0) + "%"; color: accentClr; font.pixelSize: 13; font.bold: true }
                                }
                                Canvas {
                                    id: cpuCanvas
                                    width: parent.width
                                    height: 98
                                    property var series: systemMonitorController.cpuHistory
                                    onSeriesChanged: if (visible) requestPaint()
                                    onVisibleChanged: if (visible) requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.strokeStyle = "#334155"
                                        ctx.lineWidth = 1
                                        ctx.strokeRect(0, 0, width, height)
                                        if (!series || series.length < 2) return
                                        ctx.beginPath()
                                        ctx.strokeStyle = "#0078d4"
                                        ctx.lineWidth = 2
                                        for (var i = 0; i < series.length; i++) {
                                            var x = (i / Math.max(1, series.length - 1)) * width
                                            var y = height - (Math.min(100, Math.max(0, series[i])) / 100.0) * (height - 8) - 4
                                            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                                        }
                                        ctx.stroke()
                                    }
                                }
                            }
                        }

                        // RAM Graph
                        Rectangle {
                            width: parent.width
                            height: 150
                            radius: 10
                            color: bgSurface
                            border.color: borderClr
                            border.width: 1

                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                Row {
                                    width: parent.width
                                    Text { text: "Memory Utilization (%)"; color: textPrimary; font.pixelSize: 13; font.bold: true; width: parent.width - 140 }
                                    Text { text: (systemMonitorController.memoryInfo.usedText || "0") + " (" + (systemMonitorController.memoryInfo.usagePercent || 0) + "%)"; color: okClr; font.pixelSize: 13; font.bold: true }
                                }
                                Canvas {
                                    id: ramCanvas
                                    width: parent.width
                                    height: 98
                                    property var series: systemMonitorController.ramHistory
                                    onSeriesChanged: if (visible) requestPaint()
                                    onVisibleChanged: if (visible) requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.strokeStyle = "#334155"
                                        ctx.lineWidth = 1
                                        ctx.strokeRect(0, 0, width, height)
                                        if (!series || series.length < 2) return
                                        ctx.beginPath()
                                        ctx.strokeStyle = "#16a34a"
                                        ctx.lineWidth = 2
                                        for (var i = 0; i < series.length; i++) {
                                            var x = (i / Math.max(1, series.length - 1)) * width
                                            var y = height - (Math.min(100, Math.max(0, series[i])) / 100.0) * (height - 8) - 4
                                            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                                        }
                                        ctx.stroke()
                                    }
                                }
                            }
                        }

                        // Network & Disk Throughput Summary Cards
                        Row {
                            width: parent.width
                            spacing: 12
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 96
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1
                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Text { text: "Storage Throughput"; color: textPrimary; font.pixelSize: 13; font.bold: true }
                                    Text { text: "Read: " + (systemMonitorController.storageInfo.readRateText || "Unavailable"); color: textSecondary; font.pixelSize: 12 }
                                    Text { text: "Write: " + (systemMonitorController.storageInfo.writeRateText || "Unavailable"); color: textSecondary; font.pixelSize: 12 }
                                }
                            }
                            Rectangle {
                                width: (parent.width - 12) / 2
                                height: 96
                                radius: 10
                                color: bgSurface
                                border.color: borderClr
                                border.width: 1
                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Text { text: "Network Throughput"; color: textPrimary; font.pixelSize: 13; font.bold: true }
                                    Text { text: "Download: " + (systemMonitorController.networkInfo.downRateText || "0 B/s"); color: textSecondary; font.pixelSize: 12 }
                                    Text { text: "Upload: " + (systemMonitorController.networkInfo.upRateText || "0 B/s"); color: textSecondary; font.pixelSize: 12 }
                                }
                            }
                        }
                    }
                }

                // 4. SYSTEM AUDIT SECTION
                Column {
                    visible: systemMonitorController.activeSection === "audit"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    spacing: 12

                    Row {
                        width: parent.width
                        spacing: 10
                        Column {
                            width: parent.width - 150
                            spacing: 2
                            Text { text: "On-Demand System Audit"; color: textPrimary; font.pixelSize: 18; font.bold: true }
                            Text {
                                text: "Manually inspect CPU, Memory, Graphics, Storage, Services, Audio & Security."
                                color: textSecondary
                                font.pixelSize: 12
                            }
                        }
                        Rectangle {
                            width: 140; height: 34; radius: 8
                            color: systemMonitorController.auditRunning ? errClr : accentClr
                            Text {
                                anchors.centerIn: parent
                                text: systemMonitorController.auditRunning ? "Cancel Audit" : "Run System Audit"
                                color: "#ffffff"
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (systemMonitorController.auditRunning) systemMonitorController.cancelAudit()
                                    else systemMonitorController.startAudit()
                                }
                            }
                        }
                    }

                    // Summary Row
                    Rectangle {
                        visible: !!systemMonitorController.currentAuditReport.id
                        width: parent.width
                        height: 46
                        radius: 8
                        color: bgSurface
                        border.color: borderClr
                        border.width: 1
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            spacing: 16
                            property var sum: systemMonitorController.currentAuditReport.summary || ({})
                            Text { text: "Report: " + (systemMonitorController.currentAuditReport.displayTime || ""); color: textPrimary; font.pixelSize: 12; font.bold: true }
                            Text { text: "Critical: " + (parent.sum.criticalCount || 0); color: errClr; font.pixelSize: 12; font.bold: true }
                            Text { text: "High: " + (parent.sum.highCount || 0); color: errClr; font.pixelSize: 12 }
                            Text { text: "Medium: " + (parent.sum.mediumCount || 0); color: warnClr; font.pixelSize: 12 }
                            Text { text: "Low: " + (parent.sum.lowCount || 0); color: accentClr; font.pixelSize: 12 }
                            Text { text: "Info: " + (parent.sum.infoCount || 0); color: textSecondary; font.pixelSize: 12 }
                        }
                    }

                    ListView {
                        width: parent.width
                        height: parent.height - 110
                        clip: true
                        spacing: 8
                        model: systemMonitorController.currentAuditReport.findings || []
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: findingCol.implicitHeight + 20
                            radius: 8
                            color: bgSurface
                            border.color: borderClr
                            border.width: 1

                            Column {
                                id: findingCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 4

                                Row {
                                    spacing: 8
                                    Rectangle {
                                        height: 20
                                        width: sevText.implicitWidth + 14
                                        radius: 10
                                        color: sysMonRoot.severityColor(modelData.severity)
                                        Text { id: sevText; anchors.centerIn: parent; text: modelData.severity; color: "#ffffff"; font.pixelSize: 11; font.bold: true }
                                    }
                                    Text { text: "[" + modelData.category + "] " + modelData.title; color: textPrimary; font.pixelSize: 13; font.bold: true }
                                    Text { text: "(" + modelData.confidence + ")"; color: textSecondary; font.pixelSize: 11 }
                                }
                                Text { width: parent.width; wrapMode: Text.WordWrap; text: modelData.summary; color: textPrimary; font.pixelSize: 12 }
                                Text { width: parent.width; wrapMode: Text.WordWrap; text: "Evidence: " + modelData.evidence; color: textSecondary; font.pixelSize: 11 }
                                Text { width: parent.width; wrapMode: Text.WordWrap; text: "Recommendation: " + modelData.recommendation; color: accentClr; font.pixelSize: 11 }
                            }
                        }
                    }
                }

                // 5. STARTUP & SERVICES SECTION
                Column {
                    visible: systemMonitorController.activeSection === "services"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    spacing: 10

                    Row {
                        width: parent.width
                        Text {
                            text: "Startup & Services (Failed: " + systemMonitorController.failedServiceCount + ")"
                            color: textPrimary
                            font.pixelSize: 18
                            font.bold: true
                            width: parent.width - 100
                        }
                        Rectangle {
                            width: 92; height: 28; radius: 6
                            color: accentClr
                            Text {
                                anchors.centerIn: parent
                                text: systemMonitorController.servicesLoading ? "Loading..." : "Refresh"
                                color: "#ffffff"
                                font.pixelSize: 12
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: systemMonitorController.refreshServices()
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: 8
                        color: bgSurface
                        border.color: borderClr
                        border.width: 1
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: "Boot Timing: " + (systemMonitorController.bootTiming.summary || "Unavailable")
                            color: textPrimary
                            font.pixelSize: 12
                        }
                    }

                    ListView {
                        width: parent.width
                        height: parent.height - 92
                        clip: true
                        spacing: 4
                        model: systemMonitorController.systemServices
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 36
                            radius: 6
                            color: bgSurface
                            border.color: modelData.failed ? errClr : borderClr
                            border.width: 1
                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10
                                Text { width: 220; height: parent.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: modelData.unit; color: textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { width: 88; height: parent.height; verticalAlignment: Text.AlignVCenter; text: modelData.active + "/" + modelData.sub; color: modelData.failed ? errClr : okClr; font.pixelSize: 12 }
                                Text { width: parent.width - 390; height: parent.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: modelData.description; color: textSecondary; font.pixelSize: 11 }
                                Rectangle {
                                    width: 58; height: 24; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                    color: bgSidebar; border.color: borderClr; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Logs"; color: textPrimary; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            sysMonRoot.logModalTitle = modelData.unit
                                            systemMonitorController.loadServiceLog(modelData.unit, modelData.scope === "user")
                                            sysMonRoot.logModalOpen = true
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 6. AUDIT REPORTS SECTION
                Column {
                    visible: systemMonitorController.activeSection === "reports"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    spacing: 10

                    Row {
                        width: parent.width
                        Text { text: "Audit Reports History"; color: textPrimary; font.pixelSize: 18; font.bold: true; width: parent.width - 100 }
                        Rectangle {
                            width: 92; height: 28; radius: 6; color: accentClr
                            Text { anchors.centerIn: parent; text: "Refresh"; color: "#ffffff"; font.pixelSize: 12; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: systemMonitorController.refreshReports() }
                        }
                    }

                    Rectangle {
                        visible: !!systemMonitorController.reportComparison.valid
                        width: parent.width
                        height: 40
                        radius: 8
                        color: bgSurface
                        border.color: accentClr
                        border.width: 1
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: "Comparison Delta — RAM: " + (systemMonitorController.reportComparison.ramDeltaPercent || 0) +
                                  "% | Disk: " + (systemMonitorController.reportComparison.diskDeltaPercent || 0) +
                                  "% | Failed Services: " + (systemMonitorController.reportComparison.failedServicesDelta || 0)
                            color: textPrimary
                            font.pixelSize: 12
                        }
                    }

                    ListView {
                        width: parent.width
                        height: parent.height - 92
                        clip: true
                        spacing: 6
                        model: systemMonitorController.savedReports
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 48
                            radius: 8
                            color: bgSurface
                            border.color: borderClr
                            border.width: 1
                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8
                                Column {
                                    width: parent.width - 310
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text { text: modelData.displayTime + " (" + modelData.id + ")"; color: textPrimary; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight; width: parent.width }
                                    Text { text: "Critical: " + modelData.criticalCount + " | High: " + modelData.highCount + " | RAM: " + modelData.ramUsagePercent + "%"; color: textSecondary; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    width: 54; height: 26; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                    color: accentClr
                                    Text { anchors.centerIn: parent; text: "Open"; color: "#ffffff"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            systemMonitorController.openReport(modelData.id)
                                            systemMonitorController.activeSection = "audit"
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 64; height: 26; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                    color: bgSidebar; border.color: borderClr; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Export"; color: textPrimary; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: systemMonitorController.exportReportText(modelData.id)
                                    }
                                }
                                Rectangle {
                                    width: 66; height: 26; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                    color: bgSidebar; border.color: borderClr; border.width: 1
                                    Text { anchors.centerIn: parent; text: sysMonRoot.compareBaselineId === modelData.id ? "Base ✓" : "Compare"; color: textPrimary; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (sysMonRoot.compareBaselineId.length === 0 || sysMonRoot.compareBaselineId === modelData.id) {
                                                sysMonRoot.compareBaselineId = modelData.id
                                            } else {
                                                systemMonitorController.compareReports(sysMonRoot.compareBaselineId, modelData.id)
                                                sysMonRoot.compareBaselineId = ""
                                            }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 58; height: 26; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                    color: darkTheme ? "#7f1d1d" : "#fee2e2"; border.color: errClr; border.width: 1
                                    Text { anchors.centerIn: parent; text: "Delete"; color: darkTheme ? "#fecaca" : "#991b1b"; font.pixelSize: 11 }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: systemMonitorController.deleteReport(modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }

                // 7. SETTINGS SECTION
                Column {
                    visible: systemMonitorController.activeSection === "settings"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: actionBanner.visible ? actionBanner.bottom : parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    spacing: 12

                    Text { text: "System Monitor Settings"; color: textPrimary; font.pixelSize: 18; font.bold: true }

                    Rectangle {
                        width: parent.width
                        height: 60
                        radius: 8
                        color: bgSurface; border.color: borderClr; border.width: 1
                        Row {
                            anchors.fill: parent; anchors.margins: 14; spacing: 10
                            Text { text: "Update Interval:"; color: textPrimary; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter; width: 150 }
                            Repeater {
                                model: [500, 1000, 2000, 5000]
                                delegate: Rectangle {
                                    width: 68; height: 28; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                    color: systemMonitorController.updateIntervalMs === modelData ? accentClr : bgSidebar
                                    border.color: borderClr; border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: (modelData / 1000.0) + "s"
                                        color: systemMonitorController.updateIntervalMs === modelData ? "#ffffff" : textPrimary
                                        font.pixelSize: 12
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: systemMonitorController.updateIntervalMs = modelData }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 60
                        radius: 8
                        color: bgSurface; border.color: borderClr; border.width: 1
                        Row {
                            anchors.fill: parent; anchors.margins: 14; spacing: 10
                            Text { text: "Graph History Samples:"; color: textPrimary; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter; width: 150 }
                            Repeater {
                                model: [60, 120, 300]
                                delegate: Rectangle {
                                    width: 68; height: 28; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                    color: systemMonitorController.historyCapacity === modelData ? accentClr : bgSidebar
                                    border.color: borderClr; border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: systemMonitorController.historyCapacity === modelData ? "#ffffff" : textPrimary
                                        font.pixelSize: 12
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: systemMonitorController.historyCapacity = modelData }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 60
                        radius: 8
                        color: bgSurface; border.color: borderClr; border.width: 1
                        Row {
                            anchors.fill: parent; anchors.margins: 14; spacing: 10
                            Column {
                                width: parent.width - 110
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "Lightweight Low-Overhead Mode"; color: textPrimary; font.pixelSize: 13; font.bold: true }
                                Text { text: "Skips per-process cmdline & thermal sensor scans during live ticks."; color: textSecondary; font.pixelSize: 11 }
                            }
                            Rectangle {
                                width: 84; height: 30; radius: 15; anchors.verticalCenter: parent.verticalCenter
                                color: systemMonitorController.lightweightMode ? okClr : bgSidebar
                                border.color: borderClr; border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: systemMonitorController.lightweightMode ? "Enabled" : "Disabled"
                                    color: systemMonitorController.lightweightMode ? "#ffffff" : textPrimary
                                    font.pixelSize: 12
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: systemMonitorController.lightweightMode = !systemMonitorController.lightweightMode }
                            }
                        }
                    }

                    Rectangle {
                        width: 170; height: 34; radius: 8
                        color: bgSurface; border.color: borderClr; border.width: 1
                        Text { anchors.centerIn: parent; text: "Reset Defaults"; color: textPrimary; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: systemMonitorController.resetSettingsToDefaults() }
                    }
                }
            }
        }

        // Confirm Terminate Process Modal
        Rectangle {
            visible: sysMonRoot.confirmModalOpen
            anchors.fill: parent
            color: "#80000000"
            z: 20
            MouseArea { anchors.fill: parent }

            Rectangle {
                width: 380; height: 170; radius: 12
                anchors.centerIn: parent
                color: bgSurface; border.color: borderClr; border.width: 1

                Column {
                    anchors.fill: parent; anchors.margins: 18; spacing: 12
                    Text {
                        text: sysMonRoot.confirmForce ? "Force Terminate Process?" : "End Process?"
                        color: textPrimary; font.pixelSize: 16; font.bold: true
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Send " + (sysMonRoot.confirmForce ? "SIGKILL" : "SIGTERM") +
                              " to '" + sysMonRoot.confirmName + "' (PID " + sysMonRoot.confirmPid + ")?"
                        color: textSecondary; font.pixelSize: 12
                    }
                    Row {
                        anchors.right: parent.right; spacing: 8
                        Rectangle {
                            width: 84; height: 32; radius: 6; color: bgSidebar; border.color: borderClr; border.width: 1
                            Text { anchors.centerIn: parent; text: "Cancel"; color: textPrimary; font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sysMonRoot.confirmModalOpen = false }
                        }
                        Rectangle {
                            width: 104; height: 32; radius: 6; color: errClr
                            Text { anchors.centerIn: parent; text: sysMonRoot.confirmForce ? "Force Kill" : "End Task"; color: "#ffffff"; font.pixelSize: 12; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (sysMonRoot.confirmForce) systemMonitorController.forceTerminateProcess(sysMonRoot.confirmPid)
                                    else systemMonitorController.endProcess(sysMonRoot.confirmPid)
                                    sysMonRoot.confirmModalOpen = false
                                }
                            }
                        }
                    }
                }
            }
        }

        // Process Details Modal
        Rectangle {
            visible: sysMonRoot.detailModalOpen
            anchors.fill: parent
            color: "#80000000"
            z: 20
            MouseArea { anchors.fill: parent; onClicked: sysMonRoot.detailModalOpen = false }

            Rectangle {
                width: 480; height: 270; radius: 12
                anchors.centerIn: parent
                color: bgSurface; border.color: borderClr; border.width: 1
                MouseArea { anchors.fill: parent }

                Column {
                    anchors.fill: parent; anchors.margins: 18; spacing: 8
                    property var d: systemMonitorController.selectedProcessDetails
                    Text { text: "Process Details — PID " + (parent.d.pid || ""); color: textPrimary; font.pixelSize: 16; font.bold: true }
                    Text { text: "Name: " + (parent.d.name || "Unavailable") + "  |  Threads: " + (parent.d.threads || 1); color: textPrimary; font.pixelSize: 12 }
                    Text { text: "State: " + (parent.d.state || "Unavailable") + "  |  Open FDs: " + (parent.d.openFdsText || "Unavailable"); color: textSecondary; font.pixelSize: 12 }
                    Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: "Executable: " + (parent.d.executable || "Unavailable"); color: textSecondary; font.pixelSize: 11 }
                    Text { width: parent.width; wrapMode: Text.WrapAnywhere; maximumLineCount: 4; elide: Text.ElideRight; text: "Command Line: " + (parent.d.commandLine || "Unavailable"); color: textSecondary; font.pixelSize: 11 }
                    Item { width: 1; height: 8 }
                    Rectangle {
                        anchors.right: parent.right; width: 84; height: 30; radius: 6; color: accentClr
                        Text { anchors.centerIn: parent; text: "Close"; color: "#ffffff"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sysMonRoot.detailModalOpen = false }
                    }
                }
            }
        }

        // Service Log Modal
        Rectangle {
            visible: sysMonRoot.logModalOpen
            anchors.fill: parent
            color: "#80000000"
            z: 20
            MouseArea { anchors.fill: parent; onClicked: sysMonRoot.logModalOpen = false }

            Rectangle {
                width: 620; height: 360; radius: 12
                anchors.centerIn: parent
                color: bgSurface; border.color: borderClr; border.width: 1
                MouseArea { anchors.fill: parent }

                Column {
                    anchors.fill: parent; anchors.margins: 16; spacing: 10
                    Text { text: "Service Logs — " + sysMonRoot.logModalTitle; color: textPrimary; font.pixelSize: 15; font.bold: true }
                    Flickable {
                        width: parent.width; height: parent.height - 80; clip: true
                        contentHeight: logBody.implicitHeight
                        Text {
                            id: logBody
                            width: parent.width
                            wrapMode: Text.WrapAnywhere
                            text: systemMonitorController.serviceLogText
                            color: textSecondary
                            font.pixelSize: 11
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right; width: 84; height: 30; radius: 6; color: accentClr
                        Text { anchors.centerIn: parent; text: "Close"; color: "#ffffff"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sysMonRoot.logModalOpen = false }
                    }
                }
            }
        }
    }
}
