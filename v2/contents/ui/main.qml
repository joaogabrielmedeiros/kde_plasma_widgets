import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Default widget dimensions
    width: 320
    height: calculatedHeight

    preferredRepresentation: fullRepresentation

    // Allow Plasma configurable transparency/blur container support
    Plasmoid.backgroundHints: PlasmaCore.Types.ConfigurableBackground

    // Validated configuration bindings
    readonly property int cfgUpdateInterval: {
        var raw = Number(Plasmoid.configuration.updateInterval);
        return isFinite(raw) ? Math.max(1000, Math.min(60000, Math.round(raw))) : 2000;
    }
    readonly property bool cfgShowNetwork: Plasmoid.configuration.showNetwork !== undefined ? Boolean(Plasmoid.configuration.showNetwork) : true
    readonly property bool cfgShowCpu: Plasmoid.configuration.showCpu !== undefined ? Boolean(Plasmoid.configuration.showCpu) : true
    readonly property bool cfgShowRam: Plasmoid.configuration.showRam !== undefined ? Boolean(Plasmoid.configuration.showRam) : true
    readonly property bool cfgShowGpu: Plasmoid.configuration.showGpu !== undefined ? Boolean(Plasmoid.configuration.showGpu) : true
    readonly property bool cfgShowVram: Plasmoid.configuration.showVram !== undefined ? Boolean(Plasmoid.configuration.showVram) : true
    readonly property string cfgTempUnit: Plasmoid.configuration.tempUnit === "F" ? "F" : "C"
    readonly property string cfgGpuVendor: {
        var raw = String(Plasmoid.configuration.gpuVendor || "auto").toLowerCase();
        return (raw === "nvidia" || raw === "amd" || raw === "intel") ? raw : "auto";
    }
    readonly property int cfgGpuIndex: {
        var raw = Number(Plasmoid.configuration.gpuIndex);
        return isFinite(raw) ? Math.max(0, Math.min(7, Math.round(raw))) : 0;
    }
    readonly property string cfgNetworkInterface: {
        var raw = String(Plasmoid.configuration.networkInterface || "").trim();
        return /^[a-zA-Z0-9._-]{1,32}$/.test(raw) ? raw : "";
    }
    readonly property string cfgWidgetTitle: {
        var raw = String(Plasmoid.configuration.widgetTitle || "").trim();
        return raw.length > 0 ? raw.substring(0, 40) : "System Monitor";
    }
    readonly property color cfgAccentColor: {
        var raw = String(Plasmoid.configuration.accentColor || "").trim();
        return /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(raw) ? raw : "#00f0ff";
    }
    readonly property real cfgBackgroundOpacity: {
        var raw = Number(Plasmoid.configuration.backgroundOpacity);
        return isFinite(raw) ? Math.max(0.0, Math.min(0.95, raw)) : 0.22;
    }
    readonly property int cfgCornerRadius: {
        var raw = Number(Plasmoid.configuration.cornerRadius);
        return isFinite(raw) ? Math.max(0, Math.min(30, Math.round(raw))) : 14;
    }

    // Dynamic height adapting to visible cards
    readonly property int calculatedHeight: {
        var h = 76; // Margins, header, divider
        if (cfgShowNetwork) h += 155;
        if (cfgShowCpu) h += 110;
        if (cfgShowRam) h += 80;
        if (cfgShowGpu) h += 110;
        if (cfgShowVram) h += 80;
        return Math.max(120, h);
    }

    // Live hardware metrics
    property real cpuUsage: 0.0
    property real cpuTemp: 0.0
    property real ramUsed: 0.0
    property real ramTotal: 0.0
    property real ramPct: 0.0
    property real gpuUsage: 0.0
    property real gpuTemp: 0.0
    property string gpuName: ""
    property bool vramSupported: true
    property real vramUsed: 0.0
    property real vramTotal: 0.0
    property real vramPct: 0.0
    property string netDownSpeed: "0 B/s"
    property string netUpSpeed: "0 B/s"

    // Network speed history buffers for wave charts (30 data points)
    property var netDownHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var netUpHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]

    // In-memory previous counters (eliminates insecure /tmp state files and multi-instance races)
    property bool hasPrevSample: false
    property real prevTimestamp: 0.0
    property real prevCpuTotal: 0.0
    property real prevCpuIdle: 0.0
    property real prevNetRx: 0.0
    property real prevNetTx: 0.0
    property string prevTrackedInterface: ""
    property var prevGpuRc6: ({})

    // Subprocess concurrency guard
    property bool isFetching: false
    property string activeCommand: ""

    onCfgNetworkInterfaceChanged: {
        // Reset network baseline so switching interface never causes a false speed spike
        root.prevTrackedInterface = root.cfgNetworkInterface;
        root.prevNetRx = -1.0;
        root.prevNetTx = -1.0;
        root.netDownSpeed = "0 B/s";
        root.netUpSpeed = "0 B/s";
        root.netDownHistory = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0];
        root.netUpHistory = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0];
    }

    function safeNumber(value, fallback, minVal, maxVal) {
        var n = Number(value);
        if (!isFinite(n)) return fallback;
        if (minVal !== undefined && n < minVal) n = minVal;
        if (maxVal !== undefined && n > maxVal) n = maxVal;
        return n;
    }

    function formatSpeed(speedBytes) {
        var s = safeNumber(speedBytes, 0.0, 0.0, 1e12);
        if (s < 1024.0) {
            return Math.round(s) + " B/s";
        } else if (s < 1024.0 * 1024.0) {
            return (s / 1024.0).toFixed(1) + " KB/s";
        } else if (s < 1024.0 * 1024.0 * 1024.0) {
            return (s / (1024.0 * 1024.0)).toFixed(1) + " MB/s";
        } else {
            return (s / (1024.0 * 1024.0 * 1024.0)).toFixed(2) + " GB/s";
        }
    }

    function formatTemp(tempC) {
        var c = safeNumber(tempC, 0.0, -40.0, 150.0);
        if (root.cfgTempUnit === "F") {
            return Math.round((c * 9.0 / 5.0) + 32.0) + "°F";
        }
        return Math.round(c) + "°C";
    }

    function openConfiguration() {
        var configureAction = Plasmoid.internalAction("configure");
        if (configureAction) {
            configureAction.trigger();
        }
    }

    // Build a strictly escaped, isolated Python invocation with zero user input interpolation
    function buildSafeCommand() {
        var resolved = Qt.resolvedUrl("data.py").toString();
        if (resolved.indexOf("file://") !== 0) {
            return "";
        }
        var decodedPath = "";
        try {
            decodedPath = decodeURIComponent(resolved.substring(7));
        } catch (e) {
            return "";
        }
        if (!decodedPath || /[\x00-\x1f\x7f]/.test(decodedPath) || decodedPath.slice(-8) !== "/data.py") {
            return "";
        }
        var posixQuoted = "'" + decodedPath.replace(/'/g, "'\\''") + "'";
        return "/usr/bin/python3 -I -- " + posixQuoted;
    }

    // Watchdog prevents permanent lockup if executable DataSource fails to emit onNewData
    Timer {
        id: fetchWatchdog
        interval: 8000
        repeat: false
        onTriggered: {
            if (root.isFetching) {
                if (root.activeCommand.length > 0) {
                    metricsSource.disconnectSource(root.activeCommand);
                }
                root.isFetching = false;
            }
        }
    }

    Plasma5Support.DataSource {
        id: metricsSource
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (sourceName !== root.activeCommand) {
                return;
            }
            fetchWatchdog.stop();
            root.isFetching = false;

            var exitCode = data["exit code"];
            var stdout = data["stdout"];
            if (exitCode !== 0 || typeof stdout !== "string" || stdout.length === 0 || stdout.length > 65536) {
                return;
            }

            try {
                var stats = JSON.parse(stdout.trim());
                if (stats && typeof stats === "object") {
                    root.updateStats(stats);
                }
            } catch (e) {
                console.warn("Modern SysMonitor v2: invalid collector JSON");
            }
        }

        function fetch() {
            if (root.isFetching) {
                return;
            }
            if (root.activeCommand.length === 0) {
                root.activeCommand = root.buildSafeCommand();
            }
            if (root.activeCommand.length === 0) {
                return;
            }
            root.isFetching = true;
            fetchWatchdog.restart();
            connectSource(root.activeCommand);
        }
    }

    Timer {
        id: updateTimer
        interval: root.cfgUpdateInterval
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: metricsSource.fetch()
    }

    function updateStats(stats) {
        var currTs = safeNumber(stats.timestamp_monotonic, 0.0, 0.0);
        var currCpuTotal = safeNumber(stats.cpu_total, 0.0, 0.0);
        var currCpuIdle = safeNumber(stats.cpu_idle, 0.0, 0.0);

        // Select configured network interface or aggregated non-loopback counters
        var currRx = safeNumber(stats.net_rx, 0.0, 0.0);
        var currTx = safeNumber(stats.net_tx, 0.0, 0.0);
        if (root.cfgNetworkInterface.length > 0 && stats.net_interfaces && typeof stats.net_interfaces === "object") {
            var ifacePair = stats.net_interfaces[root.cfgNetworkInterface];
            if (Array.isArray(ifacePair) && ifacePair.length >= 2) {
                currRx = safeNumber(ifacePair[0], 0.0, 0.0);
                currTx = safeNumber(ifacePair[1], 0.0, 0.0);
            } else {
                currRx = 0.0;
                currTx = 0.0;
            }
        }

        var computedCpuUsage = root.cpuUsage;
        var downVal = 0.0;
        var upVal = 0.0;

        if (root.hasPrevSample && currTs > root.prevTimestamp) {
            var totalDiff = currCpuTotal - root.prevCpuTotal;
            var idleDiff = currCpuIdle - root.prevCpuIdle;
            if (totalDiff > 0.0) {
                computedCpuUsage = safeNumber((1.0 - (idleDiff / totalDiff)) * 100.0, 0.0, 0.0, 100.0);
            }

            var dt = currTs - root.prevTimestamp;
            if (dt > 0.05 && root.prevNetRx >= 0.0 && root.prevNetTx >= 0.0) {
                var rxDiff = currRx - root.prevNetRx;
                var txDiff = currTx - root.prevNetTx;
                // Clamp negative deltas from interface resets or counter wrap
                downVal = rxDiff > 0.0 ? (rxDiff / dt) : 0.0;
                upVal = txDiff > 0.0 ? (txDiff / dt) : 0.0;
            }
        }

        var prevTsBeforeUpdate = root.prevTimestamp;
        root.hasPrevSample = true;
        root.prevTimestamp = currTs;
        root.prevCpuTotal = currCpuTotal;
        root.prevCpuIdle = currCpuIdle;
        root.prevNetRx = currRx;
        root.prevNetTx = currTx;

        root.cpuUsage = computedCpuUsage;
        root.cpuTemp = safeNumber(stats.cpu_temp, 0.0, -40.0, 150.0);
        root.ramUsed = safeNumber(stats.ram_used_gb, 0.0, 0.0);
        root.ramTotal = safeNumber(stats.ram_total_gb, 0.0, 0.0);
        root.ramPct = safeNumber(stats.ram_pct, 0.0, 0.0, 100.0);

        // Select configured GPU from multi-vendor list (NVIDIA, AMD, Intel) safely
        var selectedGpu = null;
        if (Array.isArray(stats.gpus) && stats.gpus.length > 0) {
            var candidates = stats.gpus;
            if (root.cfgGpuVendor !== "auto") {
                var filtered = [];
                for (var f = 0; f < stats.gpus.length; f++) {
                    if (stats.gpus[f] && String(stats.gpus[f].vendor || "") === root.cfgGpuVendor) {
                        filtered.push(stats.gpus[f]);
                    }
                }
                candidates = filtered;
            }
            if (candidates.length > 0) {
                if (root.cfgGpuIndex < candidates.length) {
                    selectedGpu = candidates[root.cfgGpuIndex];
                } else {
                    for (var i = 0; i < candidates.length; i++) {
                        if (candidates[i] && Number(candidates[i].index) === root.cfgGpuIndex) {
                            selectedGpu = candidates[i];
                            break;
                        }
                    }
                }
            }
        }

        // Update Intel RC6/gtidle residency map for true hardware utilization delta
        var nextRc6Map = {};
        if (Array.isArray(stats.gpus)) {
            for (var g = 0; g < stats.gpus.length; g++) {
                var gpuItem = stats.gpus[g];
                if (gpuItem && gpuItem.id && gpuItem.rc6_residency_ms !== null && gpuItem.rc6_residency_ms !== undefined) {
                    var rc6Num = Number(gpuItem.rc6_residency_ms);
                    if (isFinite(rc6Num) && rc6Num >= 0) {
                        nextRc6Map[String(gpuItem.id)] = rc6Num;
                    }
                }
            }
        }

        if (selectedGpu) {
            var computedGpuUsage = safeNumber(selectedGpu.usage, 0.0, 0.0, 100.0);
            var gpuId = String(selectedGpu.id || "");
            if (gpuId.length > 0 && nextRc6Map[gpuId] !== undefined && root.prevGpuRc6[gpuId] !== undefined) {
                var dtMs = (currTs - prevTsBeforeUpdate) * 1000.0;
                var dRc6 = nextRc6Map[gpuId] - root.prevGpuRc6[gpuId];
                if (dtMs > 50.0 && dRc6 >= 0.0) {
                    computedGpuUsage = safeNumber((1.0 - (dRc6 / dtMs)) * 100.0, computedGpuUsage, 0.0, 100.0);
                }
            }

            root.gpuUsage = computedGpuUsage;
            root.gpuTemp = safeNumber(selectedGpu.temp, 0.0, -40.0, 150.0);
            root.gpuName = String(selectedGpu.name || "");
            root.vramSupported = selectedGpu.vram_supported !== undefined ? Boolean(selectedGpu.vram_supported) : (safeNumber(selectedGpu.vram_total_gb, 0.0, 0.0) > 0.0);
            root.vramUsed = safeNumber(selectedGpu.vram_used_gb, 0.0, 0.0);
            root.vramTotal = safeNumber(selectedGpu.vram_total_gb, 0.0, 0.0);
            root.vramPct = safeNumber(selectedGpu.vram_pct, 0.0, 0.0, 100.0);
        } else {
            root.gpuUsage = 0.0;
            root.gpuTemp = 0.0;
            root.gpuName = "";
            root.vramSupported = false;
            root.vramUsed = 0.0;
            root.vramTotal = 0.0;
            root.vramPct = 0.0;
        }
        root.prevGpuRc6 = nextRc6Map;

        root.netDownSpeed = formatSpeed(downVal);
        root.netUpSpeed = formatSpeed(upVal);

        var downHist = root.netDownHistory.slice();
        downHist.push(downVal);
        if (downHist.length > 30) downHist.shift();
        root.netDownHistory = downHist;

        var upHist = root.netUpHistory.slice();
        upHist.push(upVal);
        if (upHist.length > 30) upHist.shift();
        root.netUpHistory = upHist;
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: Kirigami.Units.iconSizes.small
        Layout.minimumHeight: Kirigami.Units.iconSizes.small
        onClicked: root.expanded = !root.expanded

        Kirigami.Icon {
            anchors.fill: parent
            source: "utilities-system-monitor"
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 280
        Layout.minimumHeight: Math.min(root.calculatedHeight, 560)
        Layout.preferredWidth: 320
        Layout.preferredHeight: root.calculatedHeight

        // Custom Glassmorphic background container
        Rectangle {
            id: mainContainer
            anchors.fill: parent
            color: Qt.rgba(0.08, 0.11, 0.16, root.cfgBackgroundOpacity)
            radius: root.cfgCornerRadius
            border.color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
            border.width: 1

            // Micro-glow inner border
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                color: "transparent"
                radius: Math.max(0, root.cfgCornerRadius - 1)
                border.color: Qt.rgba(root.cfgAccentColor.r, root.cfgAccentColor.g, root.cfgAccentColor.b, 0.08)
                border.width: 1
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header Section
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: root.cfgWidgetTitle
                    color: "#ffffff"
                    font.pixelSize: 18
                    font.weight: Font.Light
                    font.family: "Inter, Outfit, Noto Sans, Helvetica Neue, Arial, sans-serif"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                QQC2.ToolButton {
                    id: configButton
                    implicitWidth: 26
                    implicitHeight: 26
                    padding: 4
                    hoverEnabled: true
                    flat: true
                    focusPolicy: Qt.NoFocus
                    Layout.alignment: Qt.AlignRight
                    Accessible.name: "Configurar Modern SysMonitor"
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: "Configurar Modern SysMonitor"
                    QQC2.ToolTip.delay: 400

                    background: Rectangle {
                        radius: 6
                        color: configButton.hovered
                               ? Qt.rgba(root.cfgAccentColor.r, root.cfgAccentColor.g, root.cfgAccentColor.b, 0.16)
                               : "transparent"
                        border.width: configButton.hovered ? 1 : 0
                        border.color: Qt.rgba(root.cfgAccentColor.r, root.cfgAccentColor.g, root.cfgAccentColor.b, 0.4)
                    }

                    contentItem: Kirigami.Icon {
                        source: "configure"
                        color: configButton.hovered ? root.cfgAccentColor : "#a0aec0"
                        isMask: true
                        implicitWidth: 16
                        implicitHeight: 16
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        cursorShape: Qt.PointingHandCursor
                    }

                    onClicked: root.openConfiguration()
                }
            }

            // Divider Line
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
            }

            // 1. Network Card
            Rectangle {
                visible: root.cfgShowNetwork
                Layout.fillWidth: true
                Layout.preferredHeight: 145
                color: Qt.rgba(1.0, 1.0, 1.0, 0.02)
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Kirigami.Icon {
                            source: "network-wired"
                            implicitWidth: 14
                            implicitHeight: 14
                            color: root.cfgAccentColor
                            isMask: true
                        }
                        Text {
                            text: root.cfgNetworkInterface.length > 0
                                  ? ("NETWORK (" + root.cfgNetworkInterface + ")")
                                  : "NETWORK"
                            color: root.cfgAccentColor
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Download:"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.netDownSpeed
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.alignment: Qt.AlignRight
                        }
                    }

                    Canvas {
                        id: downCanvas
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        property var history: root.netDownHistory
                        property color accentColor: root.cfgAccentColor
                        onHistoryChanged: requestPaint()
                        onAccentColorChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);
                            if (history.length < 2 || width <= 0 || height <= 0) return;
                            var maxVal = 10 * 1024;
                            for (var i = 0; i < history.length; i++) {
                                if (history[i] > maxVal) maxVal = history[i];
                            }
                            ctx.lineWidth = 1.5;
                            ctx.strokeStyle = accentColor.toString();
                            var grad = ctx.createLinearGradient(0, 0, 0, height);
                            grad.addColorStop(0, Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18));
                            grad.addColorStop(1, Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.0));
                            ctx.fillStyle = grad;
                            ctx.beginPath();
                            var dx = width / (history.length - 1);
                            var firstY = height - (Math.max(0, history[0]) / maxVal) * (height - 4) - 2;
                            ctx.moveTo(0, firstY);
                            for (var j = 1; j < history.length; j++) {
                                var x = j * dx;
                                var y = height - (Math.max(0, history[j]) / maxVal) * (height - 4) - 2;
                                var prevX = (j - 1) * dx;
                                var prevY = height - (Math.max(0, history[j - 1]) / maxVal) * (height - 4) - 2;
                                ctx.bezierCurveTo(prevX + dx / 2, prevY, prevX + dx / 2, y, x, y);
                            }
                            ctx.stroke();
                            ctx.lineTo(width, height);
                            ctx.lineTo(0, height);
                            ctx.closePath();
                            ctx.fill();
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Upload:"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.netUpSpeed
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.alignment: Qt.AlignRight
                        }
                    }

                    Canvas {
                        id: upCanvas
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        property var history: root.netUpHistory
                        property color accentColor: root.cfgAccentColor
                        onHistoryChanged: requestPaint()
                        onAccentColorChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);
                            if (history.length < 2 || width <= 0 || height <= 0) return;
                            var maxVal = 10 * 1024;
                            for (var i = 0; i < history.length; i++) {
                                if (history[i] > maxVal) maxVal = history[i];
                            }
                            ctx.lineWidth = 1.5;
                            ctx.strokeStyle = accentColor.toString();
                            var grad = ctx.createLinearGradient(0, 0, 0, height);
                            grad.addColorStop(0, Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18));
                            grad.addColorStop(1, Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.0));
                            ctx.fillStyle = grad;
                            ctx.beginPath();
                            var dx = width / (history.length - 1);
                            var firstY = height - (Math.max(0, history[0]) / maxVal) * (height - 4) - 2;
                            ctx.moveTo(0, firstY);
                            for (var j = 1; j < history.length; j++) {
                                var x = j * dx;
                                var y = height - (Math.max(0, history[j]) / maxVal) * (height - 4) - 2;
                                var prevX = (j - 1) * dx;
                                var prevY = height - (Math.max(0, history[j - 1]) / maxVal) * (height - 4) - 2;
                                ctx.bezierCurveTo(prevX + dx / 2, prevY, prevX + dx / 2, y, x, y);
                            }
                            ctx.stroke();
                            ctx.lineTo(width, height);
                            ctx.lineTo(0, height);
                            ctx.closePath();
                            ctx.fill();
                        }
                    }
                }
            }

            // 2. CPU Card
            Rectangle {
                visible: root.cfgShowCpu
                Layout.fillWidth: true
                Layout.preferredHeight: 100
                color: Qt.rgba(1.0, 1.0, 1.0, 0.02)
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Kirigami.Icon {
                            source: "cpu"
                            implicitWidth: 14
                            implicitHeight: 14
                            color: root.cfgAccentColor
                            isMask: true
                        }
                        Text {
                            text: "CPU"
                            color: root.cfgAccentColor
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Usage:"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.preferredWidth: 40
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            spacing: 3

                            Repeater {
                                model: 20
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 1.5
                                    color: index < Math.round((root.cpuUsage / 100.0) * 20)
                                           ? root.cfgAccentColor
                                           : Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }

                        Text {
                            text: Math.round(root.cpuUsage) + "%"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 38
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Temp:"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.preferredWidth: 40
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                radius: 3
                            }

                            Rectangle {
                                width: Math.max(0, parent.width * (Math.max(0.0, Math.min(100.0, root.cpuTemp)) / 100.0))
                                height: parent.height
                                radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: root.cfgAccentColor }
                                    GradientStop { position: 0.7; color: "#ff9f00" }
                                    GradientStop { position: 1.0; color: "#ff007f" }
                                }
                                Behavior on width { NumberAnimation { duration: 250 } }
                            }
                        }

                        Text {
                            text: root.formatTemp(root.cpuTemp)
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 38
                        }
                    }
                }
            }

            // 3. RAM Card
            Rectangle {
                visible: root.cfgShowRam
                Layout.fillWidth: true
                Layout.preferredHeight: 70
                color: Qt.rgba(1.0, 1.0, 1.0, 0.02)
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Kirigami.Icon {
                            source: "memory"
                            implicitWidth: 14
                            implicitHeight: 14
                            color: root.cfgAccentColor
                            isMask: true
                        }
                        Text {
                            text: "RAM"
                            color: root.cfgAccentColor
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Usage: " + root.ramUsed.toFixed(1) + " GB / " + root.ramTotal.toFixed(0) + " GB"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: Math.round(root.ramPct) + "%"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.alignment: Qt.AlignRight
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 8
                        spacing: 2

                        Repeater {
                            model: 26
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 1.5
                                color: index < Math.round((root.ramPct / 100.0) * 26)
                                       ? root.cfgAccentColor
                                       : Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }
                    }
                }
            }

            // 4. GPU Card
            Rectangle {
                visible: root.cfgShowGpu
                Layout.fillWidth: true
                Layout.preferredHeight: 100
                color: Qt.rgba(1.0, 1.0, 1.0, 0.02)
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Kirigami.Icon {
                            source: "video-card"
                            implicitWidth: 14
                            implicitHeight: 14
                            color: root.cfgAccentColor
                            isMask: true
                        }
                        Text {
                            text: "GPU"
                            color: root.cfgAccentColor
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                        }
                        Text {
                            visible: root.gpuName.length > 0
                            text: root.gpuName
                            color: "#a0aec0"
                            font.pixelSize: 10
                            font.family: "Noto Sans, Arial, sans-serif"
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignRight
                            Layout.fillWidth: true
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Usage:"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.preferredWidth: 40
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            spacing: 3

                            Repeater {
                                model: 20
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 1.5
                                    color: index < Math.round((root.gpuUsage / 100.0) * 20)
                                           ? root.cfgAccentColor
                                           : Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }

                        Text {
                            text: Math.round(root.gpuUsage) + "%"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 38
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Temp:"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.preferredWidth: 40
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                radius: 3
                            }

                            Rectangle {
                                width: Math.max(0, parent.width * (Math.max(0.0, Math.min(100.0, root.gpuTemp)) / 100.0))
                                height: parent.height
                                radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: root.cfgAccentColor }
                                    GradientStop { position: 0.7; color: "#ff9f00" }
                                    GradientStop { position: 1.0; color: "#ff007f" }
                                }
                                Behavior on width { NumberAnimation { duration: 250 } }
                            }
                        }

                        Text {
                            text: root.formatTemp(root.gpuTemp)
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 38
                        }
                    }
                }
            }

            // 5. VRAM Card
            Rectangle {
                visible: root.cfgShowVram
                Layout.fillWidth: true
                Layout.preferredHeight: 70
                color: Qt.rgba(1.0, 1.0, 1.0, 0.02)
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.06)
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Kirigami.Icon {
                            source: "video-card"
                            implicitWidth: 14
                            implicitHeight: 14
                            color: root.cfgAccentColor
                            isMask: true
                        }
                        Text {
                            text: "VRAM"
                            color: root.cfgAccentColor
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.vramSupported
                                  ? ("Usage: " + root.vramUsed.toFixed(1) + " GB / " + root.vramTotal.toFixed(0) + " GB")
                                  : "Usage: Shared RAM (iGPU)"
                            color: "#a0aec0"
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.vramSupported ? (Math.round(root.vramPct) + "%") : "N/A"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "Noto Sans, Arial, sans-serif"
                            Layout.alignment: Qt.AlignRight
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 8
                        spacing: 3

                        Repeater {
                            model: 20
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 1.5
                                color: index < Math.round((root.vramPct / 100.0) * 20)
                                       ? root.cfgAccentColor
                                       : Qt.rgba(1.0, 1.0, 1.0, 0.12)
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }
                    }
                }
            }

            // Spacer if user hides several cards
            Item {
                Layout.fillHeight: true
            }
        }
    }
}
