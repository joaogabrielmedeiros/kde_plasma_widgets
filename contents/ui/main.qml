import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "components" as Components

PlasmoidItem {
    id: root

    width: 320
    height: calculatedHeight

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical
                             ? compactRepresentation
                             : fullRepresentation

    Plasmoid.backgroundHints: PlasmaCore.Types.ConfigurableBackground

    // -------------------------------------------------------------------------
    // Validated configuration bindings (backward-compatible with v2.0.0)
    // -------------------------------------------------------------------------
    readonly property int cfgUpdateInterval: {
        var raw = Number(Plasmoid.configuration.updateInterval);
        return isFinite(raw) ? Math.max(1000, Math.min(60000, Math.round(raw))) : 2000;
    }
    readonly property bool cfgShowNetwork: Plasmoid.configuration.showNetwork !== undefined ? Boolean(Plasmoid.configuration.showNetwork) : true
    readonly property bool cfgShowCpu: Plasmoid.configuration.showCpu !== undefined ? Boolean(Plasmoid.configuration.showCpu) : true
    readonly property bool cfgShowRam: Plasmoid.configuration.showRam !== undefined ? Boolean(Plasmoid.configuration.showRam) : true
    readonly property bool cfgShowGpu: Plasmoid.configuration.showGpu !== undefined ? Boolean(Plasmoid.configuration.showGpu) : true
    readonly property bool cfgShowVram: Plasmoid.configuration.showVram !== undefined ? Boolean(Plasmoid.configuration.showVram) : true
    readonly property bool cfgShowDisk: Plasmoid.configuration.showDisk !== undefined ? Boolean(Plasmoid.configuration.showDisk) : true
    readonly property bool cfgShowBattery: Plasmoid.configuration.showBattery !== undefined ? Boolean(Plasmoid.configuration.showBattery) : true
    readonly property bool cfgShowSwap: Plasmoid.configuration.showSwap !== undefined ? Boolean(Plasmoid.configuration.showSwap) : true
    readonly property bool cfgShowPerCoreCpu: Plasmoid.configuration.showPerCoreCpu !== undefined ? Boolean(Plasmoid.configuration.showPerCoreCpu) : false
    readonly property string cfgTempUnit: Plasmoid.configuration.tempUnit === "F" ? "F" : "C"
    readonly property string cfgNetUnit: Plasmoid.configuration.netUnit === "bits" ? "bits" : "bytes"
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
    readonly property string cfgDiskMount: {
        var raw = String(Plasmoid.configuration.diskMount || "/").trim();
        return raw.length > 0 && raw.length <= 64 && !/[\x00-\x1f\x7f]/.test(raw) ? raw : "/";
    }
    readonly property bool cfgEnableAlerts: Plasmoid.configuration.enableAlerts !== undefined ? Boolean(Plasmoid.configuration.enableAlerts) : true
    readonly property int cfgCpuTempAlert: {
        var raw = Number(Plasmoid.configuration.cpuTempAlert);
        return isFinite(raw) ? Math.max(0, Math.min(120, Math.round(raw))) : 85;
    }
    readonly property int cfgGpuTempAlert: {
        var raw = Number(Plasmoid.configuration.gpuTempAlert);
        return isFinite(raw) ? Math.max(0, Math.min(120, Math.round(raw))) : 85;
    }
    readonly property string cfgPanelMetricsMode: {
        var raw = String(Plasmoid.configuration.panelMetricsMode || "cpu_ram");
        return (raw === "icon" || raw === "cpu_ram" || raw === "cpu_ram_net" || raw === "cpu_gpu") ? raw : "cpu_ram";
    }
    readonly property string cfgWidgetTitle: {
        var raw = String(Plasmoid.configuration.widgetTitle || "").replace(/[\x00-\x1f\x7f]/g, "").trim();
        return raw.length > 0 ? raw.substring(0, 40) : i18n("System Monitor");
    }
    readonly property bool cfgShowUptime: Plasmoid.configuration.showUptime !== undefined ? Boolean(Plasmoid.configuration.showUptime) : false
    readonly property string cfgThemePreset: {
        var raw = String(Plasmoid.configuration.themePreset || "cyberpunk").toLowerCase();
        return (raw === "cyberpunk" || raw === "oled" || raw === "minimal" || raw === "light") ? raw : "cyberpunk";
    }
    readonly property bool cfgFollowPlasmaAccent: Plasmoid.configuration.followPlasmaAccent !== undefined ? Boolean(Plasmoid.configuration.followPlasmaAccent) : false
    readonly property color cfgAccentColor: {
        var raw = String(Plasmoid.configuration.accentColor || "").trim();
        return /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(raw) ? raw : "#00f0ff";
    }
    readonly property color effectiveAccentColor: cfgFollowPlasmaAccent ? Kirigami.Theme.highlightColor : cfgAccentColor
    readonly property real cfgBackgroundOpacity: {
        var raw = Number(Plasmoid.configuration.backgroundOpacity);
        return isFinite(raw) ? Math.max(0.0, Math.min(0.95, raw)) : 0.22;
    }
    readonly property int cfgCornerRadius: {
        var raw = Number(Plasmoid.configuration.cornerRadius);
        return isFinite(raw) ? Math.max(0, Math.min(30, Math.round(raw))) : 14;
    }
    readonly property string cfgLayoutMode: {
        var raw = String(Plasmoid.configuration.layoutMode || "auto").toLowerCase();
        return (raw === "auto" || raw === "vertical" || raw === "grid" || raw === "horizontal") ? raw : "auto";
    }
    readonly property string cfgMeterStyle: {
        var raw = String(Plasmoid.configuration.meterStyle || "segmented").toLowerCase();
        return (raw === "segmented" || raw === "wave") ? raw : "segmented";
    }
    readonly property string cfgCardOrder: {
        var raw = String(Plasmoid.configuration.cardOrder || "network,cpu,ram,gpu,vram,disk,battery");
        return raw.length > 0 ? raw : "network,cpu,ram,gpu,vram,disk,battery";
    }

    // -------------------------------------------------------------------------
    // Theme palette derived from cfgThemePreset
    // -------------------------------------------------------------------------
    readonly property bool isLightTheme: cfgThemePreset === "light"
    readonly property color themeBgColor: {
        if (cfgThemePreset === "oled") return Qt.rgba(0.0, 0.0, 0.0, Math.max(0.75, cfgBackgroundOpacity));
        if (cfgThemePreset === "minimal") return Qt.rgba(0.11, 0.13, 0.16, cfgBackgroundOpacity);
        if (cfgThemePreset === "light") return Qt.rgba(0.95, 0.97, 0.99, Math.max(0.55, cfgBackgroundOpacity));
        return Qt.rgba(0.08, 0.11, 0.16, cfgBackgroundOpacity);
    }
    readonly property color themeCardBgColor: {
        if (cfgThemePreset === "oled") return Qt.rgba(1.0, 1.0, 1.0, 0.04);
        if (cfgThemePreset === "light") return Qt.rgba(0.06, 0.09, 0.16, 0.05);
        return Qt.rgba(1.0, 1.0, 1.0, 0.025);
    }
    readonly property color themeCardBorderColor: {
        if (cfgThemePreset === "oled") return Qt.rgba(1.0, 1.0, 1.0, 0.11);
        if (cfgThemePreset === "light") return Qt.rgba(0.06, 0.09, 0.16, 0.12);
        return Qt.rgba(1.0, 1.0, 1.0, 0.07);
    }
    readonly property color themeOuterBorderColor: isLightTheme
                                                   ? Qt.rgba(0.06, 0.09, 0.16, 0.16)
                                                   : Qt.rgba(1.0, 1.0, 1.0, 0.12)
    readonly property color themeDividerColor: isLightTheme
                                               ? Qt.rgba(0.06, 0.09, 0.16, 0.10)
                                               : Qt.rgba(1.0, 1.0, 1.0, 0.08)
    readonly property color themePrimaryText: isLightTheme ? "#0f172a" : "#ffffff"
    readonly property color themeSecondaryText: isLightTheme ? "#475569" : "#a0aec0"
    readonly property color themeTrackColor: isLightTheme
                                             ? Qt.rgba(0.06, 0.09, 0.16, 0.13)
                                             : Qt.rgba(1.0, 1.0, 1.0, 0.12)
    readonly property color themeAlertColor: "#ff2a6d"

    // -------------------------------------------------------------------------
    // Dynamic ordered list of active cards (recomputed only when visibility/order changes)
    // -------------------------------------------------------------------------
    readonly property var validCardKeys: ["network", "cpu", "ram", "gpu", "vram", "disk", "battery"]
    readonly property var activeCards: {
        var rawList = cfgCardOrder.split(",");
        var seen = {};
        var ordered = [];
        for (var i = 0; i < rawList.length; i++) {
            var k = rawList[i].trim().toLowerCase();
            if (validCardKeys.indexOf(k) !== -1 && !seen[k]) {
                seen[k] = true;
                ordered.push(k);
            }
        }
        for (var j = 0; j < validCardKeys.length; j++) {
            var vk = validCardKeys[j];
            if (!seen[vk]) ordered.push(vk);
        }
        var visible = [];
        for (var m = 0; m < ordered.length; m++) {
            var key = ordered[m];
            if (key === "network" && cfgShowNetwork) visible.push(key);
            else if (key === "cpu" && cfgShowCpu) visible.push(key);
            else if (key === "ram" && cfgShowRam) visible.push(key);
            else if (key === "gpu" && cfgShowGpu) visible.push(key);
            else if (key === "vram" && cfgShowVram) visible.push(key);
            else if (key === "disk" && cfgShowDisk) visible.push(key);
            else if (key === "battery" && cfgShowBattery && batteryPresent) visible.push(key);
        }
        return visible;
    }

    readonly property int calculatedHeight: {
        var h = cfgShowUptime ? 88 : 74;
        var list = activeCards;
        for (var i = 0; i < list.length; i++) {
            var k = list[i];
            if (k === "network") h += 156;
            else if (k === "cpu") h += (effectivePerCoreCpu ? 142 : 106);
            else if (k === "ram") h += (cfgShowSwap && swapTotal > 0 ? 104 : 80);
            else if (k === "gpu") h += (hasGpuExtras ? 124 : 106);
            else if (k === "vram") h += 80;
            else if (k === "disk") h += 112;
            else if (k === "battery") h += 84;
        }
        return Math.max(140, h);
    }

    // Interactive runtime toggles
    property bool isPaused: false
    property bool perCoreOverrideSet: false
    property bool perCoreOverrideVal: false
    readonly property bool effectivePerCoreCpu: perCoreOverrideSet ? perCoreOverrideVal : cfgShowPerCoreCpu

    onCfgShowPerCoreCpuChanged: {
        perCoreOverrideSet = false;
    }

    // -------------------------------------------------------------------------
    // Live hardware metrics
    // -------------------------------------------------------------------------
    property int uptimeSec: 0
    property real cpuUsage: 0.0
    property real cpuTemp: 0.0
    property real cpuFreqGhz: 0.0
    property var cpuCoreUsages: []
    property real ramUsed: 0.0
    property real ramTotal: 0.0
    property real ramPct: 0.0
    property real swapUsed: 0.0
    property real swapTotal: 0.0
    property real swapPct: 0.0
    property real gpuUsage: 0.0
    property real gpuTemp: 0.0
    property string gpuName: ""
    property real gpuPowerW: -1.0
    property int gpuFanPct: -1
    property int gpuFanRpm: -1
    readonly property bool hasGpuExtras: gpuPowerW >= 0.0 || gpuFanPct >= 0 || gpuFanRpm >= 0
    property bool vramSupported: true
    property real vramUsed: 0.0
    property real vramTotal: 0.0
    property real vramPct: 0.0
    property real netDownBytes: 0.0
    property real netUpBytes: 0.0
    property string netDownSpeed: "0 B/s"
    property string netUpSpeed: "0 B/s"
    property string netDownPeak: ""
    property string diskMountLabel: "/"
    property real diskUsed: 0.0
    property real diskTotal: 0.0
    property real diskPct: 0.0
    property real diskTemp: -1.0
    property string diskReadSpeed: "0 B/s"
    property string diskWriteSpeed: "0 B/s"
    property bool batteryPresent: false
    property real batteryPct: 0.0
    property string batteryStatus: ""
    property real batteryPowerW: -1.0
    property int batteryTimeMin: -1

    // Thermal & Low-battery alerts
    readonly property bool cpuAlertActive: cfgEnableAlerts && cfgCpuTempAlert > 0 && cpuTemp >= cfgCpuTempAlert
    readonly property bool gpuAlertActive: cfgEnableAlerts && cfgGpuTempAlert > 0 && gpuTemp >= cfgGpuTempAlert
    readonly property bool batteryAlertActive: cfgEnableAlerts && batteryPresent && batteryStatus === "Discharging" && batteryPct > 0 && batteryPct <= 15

    // History buffers (30 samples)
    function _emptyHistory() {
        return [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0];
    }
    property var netDownHistory: _emptyHistory()
    property var netUpHistory: _emptyHistory()
    property var cpuHistory: _emptyHistory()
    property var ramHistory: _emptyHistory()
    property var gpuHistory: _emptyHistory()
    property var vramHistory: _emptyHistory()
    property var diskIoHistory: _emptyHistory()

    // Stateless in-memory delta baselines & PCI name cache
    property bool hasPrevSample: false
    property real prevTimestamp: 0.0
    property real prevCpuTotal: 0.0
    property real prevCpuIdle: 0.0
    property var prevCpuCores: []
    property real prevNetRx: -1.0
    property real prevNetTx: -1.0
    property real prevDiskRead: -1.0
    property real prevDiskWrite: -1.0
    property var prevGpuRc6: ({})
    property var gpuNameCache: ({})
    property bool pciNamesSeeded: false

    // Subprocess concurrency guard
    property bool isFetching: false
    property string activeCommand: ""
    property string cachedScriptFullCmd: ""
    property string cachedScriptFastCmd: ""

    onCfgNetworkInterfaceChanged: {
        root.prevNetRx = -1.0;
        root.prevNetTx = -1.0;
        root.netDownBytes = 0.0;
        root.netUpBytes = 0.0;
        root.netDownSpeed = formatNetSpeed(0.0);
        root.netUpSpeed = formatNetSpeed(0.0);
        root.netDownHistory = _emptyHistory();
        root.netUpHistory = _emptyHistory();
        root.netDownPeak = "";
    }

    onCfgNetUnitChanged: {
        root.netDownSpeed = formatNetSpeed(root.netDownBytes);
        root.netUpSpeed = formatNetSpeed(root.netUpBytes);
        root.updateNetPeak();
    }

    // -------------------------------------------------------------------------
    // Formatters & Helpers
    // -------------------------------------------------------------------------
    function safeNumber(value, fallback, minVal, maxVal) {
        var n = Number(value);
        if (!isFinite(n)) return fallback;
        if (minVal !== undefined && n < minVal) n = minVal;
        if (maxVal !== undefined && n > maxVal) n = maxVal;
        return n;
    }

    function formatBytesSpeed(speedBytes) {
        var s = safeNumber(speedBytes, 0.0, 0.0, 1e12);
        if (s < 1024.0) return Math.round(s) + " B/s";
        if (s < 1024.0 * 1024.0) return (s / 1024.0).toFixed(1) + " KB/s";
        if (s < 1024.0 * 1024.0 * 1024.0) return (s / (1024.0 * 1024.0)).toFixed(1) + " MB/s";
        return (s / (1024.0 * 1024.0 * 1024.0)).toFixed(2) + " GB/s";
    }

    function formatNetSpeed(speedBytes) {
        var s = safeNumber(speedBytes, 0.0, 0.0, 1e12);
        if (root.cfgNetUnit === "bits") {
            var bits = s * 8.0;
            if (bits < 1000.0) return Math.round(bits) + " bps";
            if (bits < 1000.0 * 1000.0) return (bits / 1000.0).toFixed(1) + " Kbps";
            if (bits < 1000.0 * 1000.0 * 1000.0) return (bits / (1000.0 * 1000.0)).toFixed(1) + " Mbps";
            return (bits / (1000.0 * 1000.0 * 1000.0)).toFixed(2) + " Gbps";
        }
        return formatBytesSpeed(s);
    }

    function formatCompactNetSpeed(speedBytes) {
        var s = safeNumber(speedBytes, 0.0, 0.0, 1e12);
        if (root.cfgNetUnit === "bits") {
            var bits = s * 8.0;
            if (bits < 1000.0) return Math.round(bits) + "b";
            if (bits < 1e6) return (bits / 1e3).toFixed(0) + "K";
            if (bits < 1e9) return (bits / 1e6).toFixed(1) + "M";
            return (bits / 1e9).toFixed(1) + "G";
        }
        if (s < 1024.0) return Math.round(s) + "B";
        if (s < 1024.0 * 1024.0) return (s / 1024.0).toFixed(0) + "K";
        if (s < 1024.0 * 1024.0 * 1024.0) return (s / (1024.0 * 1024.0)).toFixed(1) + "M";
        return (s / (1024.0 * 1024.0 * 1024.0)).toFixed(1) + "G";
    }

    function formatTemp(tempC) {
        var c = safeNumber(tempC, 0.0, -40.0, 150.0);
        if (root.cfgTempUnit === "F") {
            return Math.round((c * 9.0 / 5.0) + 32.0) + "°F";
        }
        return Math.round(c) + "°C";
    }

    function formatUptime(sec) {
        var s = Math.max(0, Math.floor(sec));
        var d = Math.floor(s / 86400);
        var h = Math.floor((s % 86400) / 3600);
        var m = Math.floor((s % 3600) / 60);
        if (d > 0) return i18n("Up %1d %2h %3m", d, h, m);
        if (h > 0) return i18n("Up %1h %2m", h, m);
        return i18n("Up %1m", m);
    }

    function formatMinutes(mins) {
        if (mins < 0) return "";
        var h = Math.floor(mins / 60);
        var m = mins % 60;
        if (h > 0) return h + "h " + m + "m";
        return m + "m";
    }

    function pushHistory(arr, val) {
        var next = arr.slice();
        next.push(val);
        if (next.length > 30) next.shift();
        return next;
    }

    function updateNetPeak() {
        var peak = 0.0;
        for (var i = 0; i < root.netDownHistory.length; i++) {
            if (root.netDownHistory[i] > peak) peak = root.netDownHistory[i];
        }
        root.netDownPeak = peak > 1024.0 ? (i18n("Peak:") + " " + formatNetSpeed(peak)) : "";
    }

    function openConfiguration() {
        var configureAction = Plasmoid.internalAction("configure");
        if (configureAction) {
            configureAction.trigger();
        }
    }

    function openSystemMonitor() {
        launcherSource.launch();
    }

    // Strictly escaped, isolated Python invocation with zero user input interpolation
    function initSafeCommands() {
        if (cachedScriptFullCmd.length > 0) return;
        var resolved = Qt.resolvedUrl("data.py").toString();
        if (resolved.indexOf("file://") !== 0) return;
        var decodedPath = "";
        try {
            decodedPath = decodeURIComponent(resolved.substring(7));
        } catch (e) {
            return;
        }
        if (!decodedPath || /[\x00-\x1f\x7f]/.test(decodedPath) || decodedPath.slice(-8) !== "/data.py") {
            return;
        }
        var posixQuoted = "'" + decodedPath.replace(/'/g, "'\\''") + "'";
        cachedScriptFullCmd = "/usr/bin/python3 -I -- " + posixQuoted;
        cachedScriptFastCmd = "/usr/bin/python3 -I -- " + posixQuoted + " --no-pci-lookup";
    }

    // Safe one-shot app launcher for KDE Plasma System Monitor (fixed binary path, no PATH lookup)
    Plasma5Support.DataSource {
        id: launcherSource
        engine: "executable"
        connectedSources: []
        property bool isLaunching: false
        readonly property string launchCmd: "if [ -x /usr/bin/plasma-systemmonitor ]; then /usr/bin/plasma-systemmonitor >/dev/null 2>&1 & fi"
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            isLaunching = false;
        }
        function launch() {
            if (isLaunching) return;
            isLaunching = true;
            connectSource(launchCmd);
        }
    }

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
            if (exitCode !== 0 || typeof stdout !== "string" || stdout.length === 0 || stdout.length > 131072) {
                return;
            }

            try {
                var stats = JSON.parse(stdout.trim());
                if (stats && typeof stats === "object") {
                    root.updateStats(stats);
                }
            } catch (e) {
                console.warn("Modern SysMonitor: invalid collector JSON");
            }
        }

        function fetch() {
            if (root.isFetching || root.isPaused) {
                return;
            }
            root.initSafeCommands();
            var cmd = root.pciNamesSeeded ? root.cachedScriptFastCmd : root.cachedScriptFullCmd;
            if (cmd.length === 0) {
                return;
            }
            root.activeCommand = cmd;
            root.isFetching = true;
            fetchWatchdog.restart();
            connectSource(cmd);
        }
    }

    Timer {
        id: updateTimer
        interval: root.cfgUpdateInterval
        running: !root.isPaused
        repeat: true
        triggeredOnStart: true
        onTriggered: metricsSource.fetch()
    }

    // -------------------------------------------------------------------------
    // Process incoming stateless telemetry snapshot
    // -------------------------------------------------------------------------
    function updateStats(stats) {
        var currTs = safeNumber(stats.timestamp_monotonic, 0.0, 0.0);
        var currCpuTotal = safeNumber(stats.cpu_total, 0.0, 0.0);
        var currCpuIdle = safeNumber(stats.cpu_idle, 0.0, 0.0);
        var currCpuCores = Array.isArray(stats.cpu_cores) ? stats.cpu_cores : [];

        // Network interface selection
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

        var currDiskRead = safeNumber(stats.disk_read_bytes, 0.0, 0.0);
        var currDiskWrite = safeNumber(stats.disk_write_bytes, 0.0, 0.0);

        var computedCpuUsage = root.cpuUsage;
        var computedCoreUsages = root.cpuCoreUsages;
        var downVal = 0.0;
        var upVal = 0.0;
        var diskReadVal = 0.0;
        var diskWriteVal = 0.0;

        if (root.hasPrevSample && currTs > root.prevTimestamp) {
            var dt = currTs - root.prevTimestamp;

            var totalDiff = currCpuTotal - root.prevCpuTotal;
            var idleDiff = currCpuIdle - root.prevCpuIdle;
            if (totalDiff > 0.0) {
                computedCpuUsage = safeNumber((1.0 - (idleDiff / totalDiff)) * 100.0, 0.0, 0.0, 100.0);
            }

            // Per-core CPU usage deltas
            if (currCpuCores.length > 0 && currCpuCores.length === root.prevCpuCores.length) {
                var perCore = [];
                for (var c = 0; c < currCpuCores.length; c++) {
                    var cTot = safeNumber(currCpuCores[c][0], 0.0, 0.0);
                    var cIdle = safeNumber(currCpuCores[c][1], 0.0, 0.0);
                    var pTot = safeNumber(root.prevCpuCores[c][0], 0.0, 0.0);
                    var pIdle = safeNumber(root.prevCpuCores[c][1], 0.0, 0.0);
                    var dTot = cTot - pTot;
                    var dIdle = cIdle - pIdle;
                    var pct = dTot > 0.0 ? safeNumber((1.0 - (dIdle / dTot)) * 100.0, 0.0, 0.0, 100.0) : 0.0;
                    perCore.push(pct);
                }
                computedCoreUsages = perCore;
            }

            if (dt > 0.05) {
                if (root.prevNetRx >= 0.0 && root.prevNetTx >= 0.0) {
                    var rxDiff = currRx - root.prevNetRx;
                    var txDiff = currTx - root.prevNetTx;
                    downVal = rxDiff > 0.0 ? (rxDiff / dt) : 0.0;
                    upVal = txDiff > 0.0 ? (txDiff / dt) : 0.0;
                }
                if (root.prevDiskRead >= 0.0 && root.prevDiskWrite >= 0.0) {
                    var drDiff = currDiskRead - root.prevDiskRead;
                    var dwDiff = currDiskWrite - root.prevDiskWrite;
                    diskReadVal = drDiff > 0.0 ? (drDiff / dt) : 0.0;
                    diskWriteVal = dwDiff > 0.0 ? (dwDiff / dt) : 0.0;
                }
            }
        } else if (currCpuCores.length > 0 && root.cpuCoreUsages.length === 0) {
            var zeros = [];
            for (var z = 0; z < currCpuCores.length; z++) zeros.push(0.0);
            computedCoreUsages = zeros;
        }

        var prevTsBeforeUpdate = root.prevTimestamp;
        root.hasPrevSample = true;
        root.prevTimestamp = currTs;
        root.prevCpuTotal = currCpuTotal;
        root.prevCpuIdle = currCpuIdle;
        root.prevCpuCores = currCpuCores;
        root.prevNetRx = currRx;
        root.prevNetTx = currTx;
        root.prevDiskRead = currDiskRead;
        root.prevDiskWrite = currDiskWrite;

        root.uptimeSec = Math.round(safeNumber(stats.uptime_sec, 0, 0));
        root.cpuUsage = computedCpuUsage;
        root.cpuCoreUsages = computedCoreUsages;
        root.cpuTemp = safeNumber(stats.cpu_temp, 0.0, -40.0, 150.0);
        root.cpuFreqGhz = safeNumber(stats.cpu_freq_ghz, 0.0, 0.0, 20.0);

        root.ramUsed = safeNumber(stats.ram_used_gb, 0.0, 0.0);
        root.ramTotal = safeNumber(stats.ram_total_gb, 0.0, 0.0);
        root.ramPct = safeNumber(stats.ram_pct, 0.0, 0.0, 100.0);
        root.swapUsed = safeNumber(stats.swap_used_gb, 0.0, 0.0);
        root.swapTotal = safeNumber(stats.swap_total_gb, 0.0, 0.0);
        root.swapPct = safeNumber(stats.swap_pct, 0.0, 0.0, 100.0);

        // Disk capacity & temperature
        if (Array.isArray(stats.disks) && stats.disks.length > 0) {
            var matchedDisk = stats.disks[0];
            for (var d = 0; d < stats.disks.length; d++) {
                if (stats.disks[d] && String(stats.disks[d].mount || "") === root.cfgDiskMount) {
                    matchedDisk = stats.disks[d];
                    break;
                }
            }
            root.diskMountLabel = String(matchedDisk.mount || "/");
            root.diskUsed = safeNumber(matchedDisk.used_gb, 0.0, 0.0);
            root.diskTotal = safeNumber(matchedDisk.total_gb, 0.0, 0.0);
            root.diskPct = safeNumber(matchedDisk.pct, 0.0, 0.0, 100.0);
        }
        root.diskTemp = (stats.disk_temp !== null && stats.disk_temp !== undefined)
                        ? safeNumber(stats.disk_temp, -1.0, -40.0, 150.0)
                        : -1.0;
        root.diskReadSpeed = formatBytesSpeed(diskReadVal);
        root.diskWriteSpeed = formatBytesSpeed(diskWriteVal);

        // Battery
        if (stats.battery && typeof stats.battery === "object" && stats.battery.present) {
            root.batteryPresent = true;
            root.batteryPct = safeNumber(stats.battery.pct, 0.0, 0.0, 100.0);
            root.batteryStatus = String(stats.battery.status || "");
            root.batteryPowerW = (stats.battery.power_w !== null && stats.battery.power_w !== undefined)
                                 ? safeNumber(stats.battery.power_w, -1.0, 0.0, 500.0)
                                 : -1.0;
            root.batteryTimeMin = (stats.battery.time_remaining_min !== null && stats.battery.time_remaining_min !== undefined)
                                  ? Math.round(safeNumber(stats.battery.time_remaining_min, -1, 0, 9999))
                                  : -1;
        } else {
            root.batteryPresent = false;
        }

        // Multi-vendor GPU selection & PCI name caching
        var selectedGpu = null;
        var nextNameCache = root.gpuNameCache;
        var missingAnyName = false;
        if (Array.isArray(stats.gpus) && stats.gpus.length > 0) {
            for (var n = 0; n < stats.gpus.length; n++) {
                var gi = stats.gpus[n];
                if (gi && gi.id) {
                    var gid = String(gi.id);
                    var gname = String(gi.name || "");
                    if (gname.length > 0) {
                        nextNameCache[gid] = gname;
                    } else if (!nextNameCache[gid]) {
                        missingAnyName = true;
                    }
                }
            }
            root.gpuNameCache = nextNameCache;
            root.pciNamesSeeded = !missingAnyName;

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
        } else {
            root.pciNamesSeeded = true;
        }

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
            var resolvedName = String(selectedGpu.name || "");
            root.gpuName = resolvedName.length > 0 ? resolvedName : String(root.gpuNameCache[gpuId] || "");
            root.gpuPowerW = (selectedGpu.power_w !== null && selectedGpu.power_w !== undefined)
                             ? safeNumber(selectedGpu.power_w, -1.0, 0.0, 2000.0)
                             : -1.0;
            root.gpuFanPct = (selectedGpu.fan_pct !== null && selectedGpu.fan_pct !== undefined)
                             ? Math.round(safeNumber(selectedGpu.fan_pct, -1, 0, 100))
                             : -1;
            root.gpuFanRpm = (selectedGpu.fan_rpm !== null && selectedGpu.fan_rpm !== undefined)
                             ? Math.round(safeNumber(selectedGpu.fan_rpm, -1, 0, 20000))
                             : -1;
            root.vramSupported = selectedGpu.vram_supported !== undefined
                                 ? Boolean(selectedGpu.vram_supported)
                                 : (safeNumber(selectedGpu.vram_total_gb, 0.0, 0.0) > 0.0);
            root.vramUsed = safeNumber(selectedGpu.vram_used_gb, 0.0, 0.0);
            root.vramTotal = safeNumber(selectedGpu.vram_total_gb, 0.0, 0.0);
            root.vramPct = safeNumber(selectedGpu.vram_pct, 0.0, 0.0, 100.0);
        } else {
            root.gpuUsage = 0.0;
            root.gpuTemp = 0.0;
            root.gpuName = "";
            root.gpuPowerW = -1.0;
            root.gpuFanPct = -1;
            root.gpuFanRpm = -1;
            root.vramSupported = false;
            root.vramUsed = 0.0;
            root.vramTotal = 0.0;
            root.vramPct = 0.0;
        }
        root.prevGpuRc6 = nextRc6Map;

        // Update network & history buffers
        root.netDownBytes = downVal;
        root.netUpBytes = upVal;
        root.netDownSpeed = formatNetSpeed(downVal);
        root.netUpSpeed = formatNetSpeed(upVal);

        root.netDownHistory = pushHistory(root.netDownHistory, downVal);
        root.netUpHistory = pushHistory(root.netUpHistory, upVal);
        root.cpuHistory = pushHistory(root.cpuHistory, root.cpuUsage);
        root.ramHistory = pushHistory(root.ramHistory, root.ramPct);
        root.gpuHistory = pushHistory(root.gpuHistory, root.gpuUsage);
        root.vramHistory = pushHistory(root.vramHistory, root.vramPct);
        root.diskIoHistory = pushHistory(root.diskIoHistory, diskReadVal + diskWriteVal);
        root.updateNetPeak();
    }

    // -------------------------------------------------------------------------
    // Compact Representation (Plasma Panel: live inline metrics or clean icon)
    // -------------------------------------------------------------------------
    compactRepresentation: MouseArea {
        id: compactRoot

        readonly property bool isHorizontalPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        readonly property bool showInline: isHorizontalPanel && root.cfgPanelMetricsMode !== "icon"

        Layout.minimumWidth: showInline ? compactRow.implicitWidth + 10 : Kirigami.Units.iconSizes.small
        Layout.preferredWidth: showInline ? compactRow.implicitWidth + 12 : Kirigami.Units.iconSizes.medium
        Layout.minimumHeight: Kirigami.Units.iconSizes.small

        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded

        QQC2.ToolTip.visible: containsMouse
        QQC2.ToolTip.delay: 350
        QQC2.ToolTip.text: {
            var lines = [
                i18n("CPU: %1% (%2)", Math.round(root.cpuUsage), root.formatTemp(root.cpuTemp)),
                i18n("RAM: %1 / %2 GB (%3%)", root.ramUsed.toFixed(1), root.ramTotal.toFixed(0), Math.round(root.ramPct))
            ];
            if (root.cfgShowGpu) {
                lines.push(i18n("GPU: %1% (%2)", Math.round(root.gpuUsage), root.formatTemp(root.gpuTemp)));
            }
            if (root.cfgShowNetwork) {
                lines.push(i18n("Net: ↓ %1  ↑ %2", root.netDownSpeed, root.netUpSpeed));
            }
            if (root.cfgShowDisk) {
                lines.push(i18n("Disk (%1): %2%", root.diskMountLabel, Math.round(root.diskPct)));
            }
            return lines.join("\n");
        }

        RowLayout {
            id: compactRow
            anchors.centerIn: parent
            spacing: 6

            Kirigami.Icon {
                source: "utilities-system-monitor"
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: Kirigami.Units.iconSizes.smallMedium
                color: (root.cpuAlertActive || root.gpuAlertActive || root.batteryAlertActive)
                       ? root.themeAlertColor
                       : (compactRoot.showInline ? root.effectiveAccentColor : Kirigami.Theme.textColor)
                isMask: compactRoot.showInline || root.cpuAlertActive || root.gpuAlertActive
            }

            RowLayout {
                visible: compactRoot.showInline
                spacing: 8

                Text {
                    text: "CPU " + Math.round(root.cpuUsage) + "%"
                    color: root.cpuAlertActive ? root.themeAlertColor : Kirigami.Theme.textColor
                    font.pixelSize: 11
                    font.bold: true
                    font.family: "Noto Sans, Arial, sans-serif"
                }

                Text {
                    visible: root.cfgPanelMetricsMode === "cpu_ram" || root.cfgPanelMetricsMode === "cpu_ram_net"
                    text: "RAM " + Math.round(root.ramPct) + "%"
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                }

                Text {
                    visible: root.cfgPanelMetricsMode === "cpu_gpu"
                    text: "GPU " + Math.round(root.gpuUsage) + "%"
                    color: root.gpuAlertActive ? root.themeAlertColor : Kirigami.Theme.textColor
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                }

                Text {
                    visible: root.cfgPanelMetricsMode === "cpu_ram_net"
                    text: "↓" + root.formatCompactNetSpeed(root.netDownBytes)
                    color: root.effectiveAccentColor
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // Full Representation (Desktop Widget & Panel Popup)
    // -------------------------------------------------------------------------
    fullRepresentation: Item {
        id: fullRoot

        Layout.minimumWidth: 270
        Layout.minimumHeight: Math.min(root.calculatedHeight, 360)
        Layout.preferredWidth: root.cfgLayoutMode === "grid" ? 600 : (root.cfgLayoutMode === "horizontal" ? 840 : 320)
        Layout.preferredHeight: root.cfgLayoutMode === "horizontal"
                                ? 210
                                : (root.cfgLayoutMode === "grid"
                                   ? Math.max(240, Math.ceil(root.calculatedHeight * 0.58))
                                   : root.calculatedHeight)

        readonly property string resolvedLayout: {
            if (root.cfgLayoutMode !== "auto") return root.cfgLayoutMode;
            if (width >= 720 && height <= 250) return "horizontal";
            if (width >= 520) return "grid";
            return "vertical";
        }

        readonly property int gridColumns: {
            if (resolvedLayout === "horizontal") return Math.max(1, root.activeCards.length);
            if (resolvedLayout === "grid") return 2;
            return 1;
        }

        // Glassmorphic / Theme-aware background container
        Rectangle {
            id: mainContainer
            anchors.fill: parent
            color: root.themeBgColor
            radius: root.cfgCornerRadius
            border.color: root.themeOuterBorderColor
            border.width: 1

            // Micro-glow inner border for cyberpunk/oled themes
            Rectangle {
                visible: root.cfgThemePreset === "cyberpunk" || root.cfgThemePreset === "oled"
                anchors.fill: parent
                anchors.margins: 1
                color: "transparent"
                radius: Math.max(0, root.cfgCornerRadius - 1)
                border.color: Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.10)
                border.width: 1
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8

            // Header Section
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: root.cfgWidgetTitle
                        color: root.themePrimaryText
                        font.pixelSize: 18
                        font.weight: Font.Light
                        font.family: "Inter, Outfit, Noto Sans, Helvetica Neue, Arial, sans-serif"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        visible: root.cfgShowUptime && root.uptimeSec > 0
                        text: root.isPaused
                              ? (root.formatUptime(root.uptimeSec) + " • " + i18n("Paused"))
                              : root.formatUptime(root.uptimeSec)
                        color: root.isPaused ? "#ff9f00" : root.themeSecondaryText
                        font.pixelSize: 10
                        font.family: "Noto Sans, Arial, sans-serif"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Pause / Resume toggle
                QQC2.ToolButton {
                    id: pauseButton
                    implicitWidth: 24
                    implicitHeight: 24
                    padding: 4
                    hoverEnabled: true
                    flat: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: root.isPaused ? i18n("Resume updates") : i18n("Pause updates")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: root.isPaused ? i18n("Resume updates") : i18n("Pause updates")
                    QQC2.ToolTip.delay: 400

                    background: Rectangle {
                        radius: 6
                        color: pauseButton.hovered || root.isPaused
                               ? Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.16)
                               : "transparent"
                        border.width: pauseButton.hovered ? 1 : 0
                        border.color: Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.4)
                    }

                    contentItem: Kirigami.Icon {
                        source: root.isPaused ? "media-playback-start" : "media-playback-pause"
                        color: root.isPaused ? "#ff9f00" : (pauseButton.hovered ? root.effectiveAccentColor : root.themeSecondaryText)
                        isMask: true
                        implicitWidth: 14
                        implicitHeight: 14
                    }

                    onClicked: {
                        root.isPaused = !root.isPaused;
                        if (!root.isPaused) {
                            metricsSource.fetch();
                        }
                    }
                }

                // Launch KDE Plasma System Monitor
                QQC2.ToolButton {
                    id: monitorAppButton
                    implicitWidth: 24
                    implicitHeight: 24
                    padding: 4
                    hoverEnabled: true
                    flat: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: i18n("Open Plasma System Monitor")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: i18n("Open Plasma System Monitor")
                    QQC2.ToolTip.delay: 400

                    background: Rectangle {
                        radius: 6
                        color: monitorAppButton.hovered
                               ? Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.16)
                               : "transparent"
                        border.width: monitorAppButton.hovered ? 1 : 0
                        border.color: Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.4)
                    }

                    contentItem: Kirigami.Icon {
                        source: "utilities-system-monitor"
                        color: monitorAppButton.hovered ? root.effectiveAccentColor : root.themeSecondaryText
                        isMask: true
                        implicitWidth: 14
                        implicitHeight: 14
                    }

                    onClicked: root.openSystemMonitor()
                }

                // Configure Settings button
                QQC2.ToolButton {
                    id: configButton
                    implicitWidth: 24
                    implicitHeight: 24
                    padding: 4
                    hoverEnabled: true
                    flat: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: i18n("Configure Modern SysMonitor")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: i18n("Configure Modern SysMonitor")
                    QQC2.ToolTip.delay: 400

                    background: Rectangle {
                        radius: 6
                        color: configButton.hovered
                               ? Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.16)
                               : "transparent"
                        border.width: configButton.hovered ? 1 : 0
                        border.color: Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.4)
                    }

                    contentItem: Kirigami.Icon {
                        source: "configure"
                        color: configButton.hovered ? root.effectiveAccentColor : root.themeSecondaryText
                        isMask: true
                        implicitWidth: 14
                        implicitHeight: 14
                    }

                    onClicked: root.openConfiguration()
                }
            }

            // Divider Line
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.themeDividerColor
            }

            // Scrollable Responsive Card Grid
            Flickable {
                id: cardsFlickable
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: cardsGrid.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height + 2

                QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                    policy: cardsFlickable.contentHeight > cardsFlickable.height + 2
                            ? QQC2.ScrollBar.AsNeeded
                            : QQC2.ScrollBar.AlwaysOff
                }

                GridLayout {
                    id: cardsGrid
                    width: cardsFlickable.width
                    columns: fullRoot.gridColumns
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: root.activeCards

                        Loader {
                            id: cardLoader
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            sourceComponent: {
                                if (modelData === "network") return networkCardComp;
                                if (modelData === "cpu") return cpuCardComp;
                                if (modelData === "ram") return ramCardComp;
                                if (modelData === "gpu") return gpuCardComp;
                                if (modelData === "vram") return vramCardComp;
                                if (modelData === "disk") return diskCardComp;
                                if (modelData === "battery") return batteryCardComp;
                                return null;
                            }
                        }
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // Card Components
    // -------------------------------------------------------------------------

    // 1. Network Card
    Component {
        id: networkCardComp

        Components.MetricCard {
            implicitHeight: 146
            iconName: "network-wired"
            title: root.cfgNetworkInterface.length > 0
                   ? (i18n("NETWORK") + " (" + root.cfgNetworkInterface + ")")
                   : i18n("NETWORK")
            subtitle: root.netDownPeak
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Download:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.fillWidth: true
                }
                Text {
                    text: root.netDownSpeed
                    color: root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }

            Components.WaveChart {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                history: root.netDownHistory
                accentColor: root.effectiveAccentColor
                minScale: 10240.0
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Upload:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.fillWidth: true
                }
                Text {
                    text: root.netUpSpeed
                    color: root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }

            Components.WaveChart {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                history: root.netUpHistory
                accentColor: root.effectiveAccentColor
                minScale: 10240.0
            }
        }
    }

    // 2. CPU Card (click to toggle per-core equalizer)
    Component {
        id: cpuCardComp

        Components.MetricCard {
            implicitHeight: root.effectivePerCoreCpu && root.cpuCoreUsages.length > 0 ? 132 : 98
            iconName: "cpu"
            title: i18n("CPU")
            subtitle: root.cpuFreqGhz > 0.0
                      ? (root.cpuFreqGhz.toFixed(2) + " GHz")
                      : ""
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText
            alertColor: root.themeAlertColor
            alertActive: root.cpuAlertActive
            interactive: root.cpuCoreUsages.length > 0
            onClicked: {
                root.perCoreOverrideSet = true;
                root.perCoreOverrideVal = !root.effectivePerCoreCpu;
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Usage:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.preferredWidth: 44
                }

                Components.SegmentedBar {
                    visible: root.cfgMeterStyle === "segmented"
                    Layout.fillWidth: true
                    value: root.cpuUsage
                    segments: 20
                    accentColor: root.effectiveAccentColor
                    trackColor: root.themeTrackColor
                    dynamicColor: root.cfgEnableAlerts
                }

                Components.WaveChart {
                    visible: root.cfgMeterStyle === "wave"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 16
                    history: root.cpuHistory
                    accentColor: root.effectiveAccentColor
                    fixedMax: 100.0
                }

                Text {
                    text: Math.round(root.cpuUsage) + "%"
                    color: root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 38
                }
            }

            Components.CoreEqualizer {
                visible: root.effectivePerCoreCpu && root.cpuCoreUsages.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                coreUsages: root.cpuCoreUsages
                accentColor: root.effectiveAccentColor
                trackColor: root.themeTrackColor
                criticalColor: root.themeAlertColor
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Temp:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.preferredWidth: 44
                }

                Components.ThermalBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    tempC: root.cpuTemp
                    accentColor: root.effectiveAccentColor
                    trackColor: root.themeTrackColor
                }

                Text {
                    text: root.formatTemp(root.cpuTemp)
                    color: root.cpuAlertActive ? root.themeAlertColor : root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 38
                }
            }
        }
    }

    // 3. RAM & Swap Card
    Component {
        id: ramCardComp

        Components.MetricCard {
            implicitHeight: (root.cfgShowSwap && root.swapTotal > 0.0) ? 94 : 72
            iconName: "memory"
            title: i18n("RAM")
            subtitle: (root.cfgShowSwap && root.swapTotal > 0.0)
                      ? (i18n("Swap:") + " " + root.swapUsed.toFixed(1) + "/" + root.swapTotal.toFixed(0) + " GB")
                      : ""
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Usage:") + " " + root.ramUsed.toFixed(1) + " GB / " + root.ramTotal.toFixed(0) + " GB"
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: Math.round(root.ramPct) + "%"
                    color: root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }

            Components.SegmentedBar {
                visible: root.cfgMeterStyle === "segmented"
                Layout.fillWidth: true
                value: root.ramPct
                segments: 20
                accentColor: root.effectiveAccentColor
                trackColor: root.themeTrackColor
                dynamicColor: root.cfgEnableAlerts
            }

            Components.WaveChart {
                visible: root.cfgMeterStyle === "wave"
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                history: root.ramHistory
                accentColor: root.effectiveAccentColor
                fixedMax: 100.0
            }

            // Compact Swap/ZRAM thin bar when available
            RowLayout {
                visible: root.cfgShowSwap && root.swapTotal > 0.0
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: i18n("Swap:")
                    color: root.themeSecondaryText
                    font.pixelSize: 10
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.preferredWidth: 36
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4

                    Rectangle {
                        anchors.fill: parent
                        radius: 2
                        color: root.themeTrackColor
                    }

                    Rectangle {
                        width: Math.max(0, parent.width * (Math.max(0.0, Math.min(100.0, root.swapPct)) / 100.0))
                        height: parent.height
                        radius: 2
                        color: Qt.rgba(root.effectiveAccentColor.r, root.effectiveAccentColor.g, root.effectiveAccentColor.b, 0.7)
                        Behavior on width { NumberAnimation { duration: 200 } }
                    }
                }

                Text {
                    text: Math.round(root.swapPct) + "%"
                    color: root.themeSecondaryText
                    font.pixelSize: 10
                    font.family: "Noto Sans, Arial, sans-serif"
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 30
                }
            }
        }
    }

    // 4. GPU Card
    Component {
        id: gpuCardComp

        Components.MetricCard {
            implicitHeight: root.hasGpuExtras ? 116 : 98
            iconName: "video-card"
            title: i18n("GPU")
            subtitle: root.gpuName
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText
            alertColor: root.themeAlertColor
            alertActive: root.gpuAlertActive

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: i18n("Usage:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.preferredWidth: 44
                }

                Components.SegmentedBar {
                    visible: root.cfgMeterStyle === "segmented"
                    Layout.fillWidth: true
                    value: root.gpuUsage
                    segments: 20
                    accentColor: root.effectiveAccentColor
                    trackColor: root.themeTrackColor
                    dynamicColor: root.cfgEnableAlerts
                }

                Components.WaveChart {
                    visible: root.cfgMeterStyle === "wave"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 16
                    history: root.gpuHistory
                    accentColor: root.effectiveAccentColor
                    fixedMax: 100.0
                }

                Text {
                    text: Math.round(root.gpuUsage) + "%"
                    color: root.themePrimaryText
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
                    text: i18n("Temp:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.preferredWidth: 44
                }

                Components.ThermalBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    tempC: root.gpuTemp
                    accentColor: root.effectiveAccentColor
                    trackColor: root.themeTrackColor
                }

                Text {
                    text: root.formatTemp(root.gpuTemp)
                    color: root.gpuAlertActive ? root.themeAlertColor : root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 38
                }
            }

            // Optional GPU Power Draw & Fan readout
            RowLayout {
                visible: root.hasGpuExtras
                Layout.fillWidth: true
                spacing: 8

                Text {
                    visible: root.gpuPowerW >= 0.0
                    text: i18n("Power:") + " " + root.gpuPowerW.toFixed(1) + " W"
                    color: root.themeSecondaryText
                    font.pixelSize: 10
                    font.family: "Noto Sans, Arial, sans-serif"
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.gpuFanPct >= 0 || root.gpuFanRpm >= 0
                    text: {
                        if (root.gpuFanPct >= 0) return i18n("Fan:") + " " + root.gpuFanPct + "%";
                        return i18n("Fan:") + " " + root.gpuFanRpm + " RPM";
                    }
                    color: root.themeSecondaryText
                    font.pixelSize: 10
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }
        }
    }

    // 5. VRAM Card
    Component {
        id: vramCardComp

        Components.MetricCard {
            implicitHeight: 72
            iconName: "video-card"
            title: i18n("VRAM")
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.vramSupported
                          ? (i18n("Usage:") + " " + root.vramUsed.toFixed(1) + " GB / " + root.vramTotal.toFixed(0) + " GB")
                          : (i18n("Usage:") + " " + i18n("Shared RAM (iGPU)"))
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: root.vramSupported ? (Math.round(root.vramPct) + "%") : i18n("N/A")
                    color: root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }

            Components.SegmentedBar {
                visible: root.cfgMeterStyle === "segmented"
                Layout.fillWidth: true
                value: root.vramSupported ? root.vramPct : 0.0
                segments: 20
                accentColor: root.effectiveAccentColor
                trackColor: root.themeTrackColor
                dynamicColor: root.cfgEnableAlerts
            }

            Components.WaveChart {
                visible: root.cfgMeterStyle === "wave"
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                history: root.vramHistory
                accentColor: root.effectiveAccentColor
                fixedMax: 100.0
            }
        }
    }

    // 6. Disk & I/O Card
    Component {
        id: diskCardComp

        Components.MetricCard {
            implicitHeight: 104
            iconName: "drive-harddisk"
            title: i18n("DISK") + " (" + root.diskMountLabel + ")"
            subtitle: root.diskTemp >= 0.0 ? root.formatTemp(root.diskTemp) : ""
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.diskTotal > 0.0
                          ? (root.diskUsed.toFixed(1) + " GB / " + root.diskTotal.toFixed(0) + " GB")
                          : i18n("Unavailable")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: Math.round(root.diskPct) + "%"
                    color: root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }

            Components.SegmentedBar {
                Layout.fillWidth: true
                value: root.diskPct
                segments: 20
                accentColor: root.effectiveAccentColor
                trackColor: root.themeTrackColor
                dynamicColor: root.cfgEnableAlerts
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "R: " + root.diskReadSpeed
                    color: root.themeSecondaryText
                    font.pixelSize: 10
                    font.family: "Noto Sans, Arial, sans-serif"
                }

                Components.WaveChart {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 14
                    history: root.diskIoHistory
                    accentColor: root.effectiveAccentColor
                    minScale: 102400.0
                }

                Text {
                    text: "W: " + root.diskWriteSpeed
                    color: root.themeSecondaryText
                    font.pixelSize: 10
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }
        }
    }

    // 7. Battery Card (auto-shown on laptops)
    Component {
        id: batteryCardComp

        Components.MetricCard {
            implicitHeight: 76
            iconName: root.batteryStatus === "Charging" ? "battery-charging" : "battery"
            title: i18n("BATTERY")
            subtitle: {
                var parts = [];
                if (root.batteryStatus.length > 0) parts.push(root.batteryStatus);
                if (root.batteryTimeMin > 0) parts.push(root.formatMinutes(root.batteryTimeMin));
                return parts.join(" • ");
            }
            accentColor: root.effectiveAccentColor
            cardBgColor: root.themeCardBgColor
            cardBorderColor: root.themeCardBorderColor
            secondaryTextColor: root.themeSecondaryText
            alertColor: root.themeAlertColor
            alertActive: root.batteryAlertActive

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.batteryPowerW >= 0.0
                          ? (i18n("Power:") + " " + root.batteryPowerW.toFixed(1) + " W")
                          : i18n("Charge:")
                    color: root.themeSecondaryText
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.fillWidth: true
                }
                Text {
                    text: Math.round(root.batteryPct) + "%"
                    color: root.batteryAlertActive ? root.themeAlertColor : root.themePrimaryText
                    font.bold: true
                    font.pixelSize: 11
                    font.family: "Noto Sans, Arial, sans-serif"
                    Layout.alignment: Qt.AlignRight
                }
            }

            Components.SegmentedBar {
                Layout.fillWidth: true
                value: root.batteryPct
                segments: 20
                accentColor: root.batteryAlertActive ? root.themeAlertColor : root.effectiveAccentColor
                trackColor: root.themeTrackColor
            }
        }
    }
}
