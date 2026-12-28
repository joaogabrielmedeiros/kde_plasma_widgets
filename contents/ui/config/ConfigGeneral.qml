import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as Plasma5Support

KCM.SimpleKCM {
    id: configGeneral

    property int cfg_updateInterval
    property string cfg_tempUnit
    property string cfg_netUnit
    property string cfg_panelMetricsMode
    property alias cfg_showSwap: showSwapCheck.checked
    property alias cfg_showPerCoreCpu: showPerCoreCheck.checked
    property string cfg_gpuVendor
    property alias cfg_gpuIndex: gpuIndexSpin.value
    property string cfg_networkInterface
    property string cfg_diskMount
    property alias cfg_enableAlerts: enableAlertsCheck.checked
    property alias cfg_cpuTempAlert: cpuAlertSpin.value
    property alias cfg_gpuTempAlert: gpuAlertSpin.value

    // Auto-discovered hardware lists from data.py
    property var detectedInterfaces: []
    property var detectedDisks: ["/"]
    property var detectedGpus: []

    function buildProbeCommand() {
        var resolved = Qt.resolvedUrl("../data.py").toString();
        if (resolved.indexOf("file://") !== 0) return "";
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

    Plasma5Support.DataSource {
        id: probeSource
        engine: "executable"
        connectedSources: []
        property string activeCmd: ""

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            activeCmd = "";
            if (data["exit code"] !== 0 || typeof data["stdout"] !== "string" || data["stdout"].length === 0 || data["stdout"].length > 131072) return;
            try {
                var parsed = JSON.parse(data["stdout"].trim());
                if (!parsed || typeof parsed !== "object") return;

                if (parsed.net_interfaces && typeof parsed.net_interfaces === "object") {
                    var ifaces = Object.keys(parsed.net_interfaces).sort();
                    configGeneral.detectedInterfaces = ifaces;
                }
                if (Array.isArray(parsed.disks) && parsed.disks.length > 0) {
                    var mounts = [];
                    for (var i = 0; i < parsed.disks.length; i++) {
                        if (parsed.disks[i] && parsed.disks[i].mount) {
                            mounts.push(String(parsed.disks[i].mount));
                        }
                    }
                    if (mounts.length > 0) configGeneral.detectedDisks = mounts;
                }
                if (Array.isArray(parsed.gpus)) {
                    var gpuList = [];
                    for (var g = 0; g < parsed.gpus.length; g++) {
                        if (parsed.gpus[g]) {
                            gpuList.push("#" + g + " [" + String(parsed.gpus[g].vendor || "").toUpperCase() + "] " + String(parsed.gpus[g].name || "GPU"));
                        }
                    }
                    configGeneral.detectedGpus = gpuList;
                }
            } catch (e) {
                // Ignore probe errors cleanly
            }
        }
    }

    Component.onCompleted: {
        var cmd = buildProbeCommand();
        if (cmd.length > 0) {
            probeSource.activeCmd = cmd;
            probeSource.connectSource(cmd);
        }
    }

    Component.onDestruction: {
        if (probeSource.activeCmd.length > 0) {
            probeSource.disconnectSource(probeSource.activeCmd);
            probeSource.activeCmd = "";
        }
    }

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: intervalSpin
            Kirigami.FormData.label: i18n("Update interval:")
            from: 1
            to: 60
            stepSize: 1
            editable: true
            value: Math.max(1, Math.min(60, Math.round(configGeneral.cfg_updateInterval / 1000)))
            textFromValue: function(val) { return val + " s"; }
            valueFromText: function(text) {
                var parsed = parseInt(text, 10);
                return isNaN(parsed) ? 2 : Math.max(1, Math.min(60, parsed));
            }
            onValueModified: {
                configGeneral.cfg_updateInterval = value * 1000;
            }
        }

        QQC2.ComboBox {
            id: tempUnitCombo
            Kirigami.FormData.label: i18n("Temperature unit:")
            model: [i18n("Celsius (°C)"), i18n("Fahrenheit (°F)")]
            currentIndex: configGeneral.cfg_tempUnit === "F" ? 1 : 0
            onActivated: function(idx) {
                configGeneral.cfg_tempUnit = (idx === 1) ? "F" : "C";
            }
        }

        QQC2.ComboBox {
            id: netUnitCombo
            Kirigami.FormData.label: i18n("Network speed unit:")
            model: [i18n("Bytes/s (KB/s, MB/s)"), i18n("Bits/s (Kbps, Mbps)")]
            currentIndex: configGeneral.cfg_netUnit === "bits" ? 1 : 0
            onActivated: function(idx) {
                configGeneral.cfg_netUnit = (idx === 1) ? "bits" : "bytes";
            }
        }

        QQC2.ComboBox {
            id: panelModeCombo
            Kirigami.FormData.label: i18n("Panel compact view:")
            model: [
                { text: i18n("Icon only"), value: "icon" },
                { text: i18n("Inline CPU & RAM"), value: "cpu_ram" },
                { text: i18n("Inline CPU, RAM & Download"), value: "cpu_ram_net" },
                { text: i18n("Inline CPU & GPU"), value: "cpu_gpu" }
            ]
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < model.length; i++) {
                    if (model[i].value === configGeneral.cfg_panelMetricsMode) return i;
                }
                return 1;
            }
            onActivated: function(idx) {
                if (idx >= 0 && idx < model.length) {
                    configGeneral.cfg_panelMetricsMode = model[idx].value;
                }
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Telemetry Details")
        }

        QQC2.CheckBox {
            id: showSwapCheck
            text: i18n("Show Swap / ZRAM bar inside RAM card")
        }

        QQC2.CheckBox {
            id: showPerCoreCheck
            text: i18n("Show per-core CPU equalizer by default (also clickable on CPU card)")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Sensors & Hardware")
        }

        QQC2.ComboBox {
            id: gpuVendorCombo
            Kirigami.FormData.label: i18n("GPU vendor:")
            model: [
                { text: i18n("Auto (NVIDIA / AMD / Intel)"), value: "auto" },
                { text: "NVIDIA", value: "nvidia" },
                { text: "AMD (amdgpu / radeon)", value: "amd" },
                { text: "Intel (i915 / xe)", value: "intel" }
            ]
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < model.length; i++) {
                    if (model[i].value === configGeneral.cfg_gpuVendor) return i;
                }
                return 0;
            }
            onActivated: function(idx) {
                if (idx >= 0 && idx < model.length) {
                    configGeneral.cfg_gpuVendor = model[idx].value;
                }
            }
        }

        QQC2.SpinBox {
            id: gpuIndexSpin
            Kirigami.FormData.label: i18n("GPU index:")
            from: 0
            to: 7
            stepSize: 1
        }

        QQC2.Label {
            visible: configGeneral.detectedGpus.length > 0
            text: i18n("Detected:") + " " + configGeneral.detectedGpus.join("  •  ")
            font: Kirigami.Theme.smallFont
            opacity: 0.72
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        QQC2.ComboBox {
            id: netIfaceCombo
            Kirigami.FormData.label: i18n("Network interface:")
            editable: true
            model: {
                var items = [i18n("All active (auto)")];
                for (var i = 0; i < configGeneral.detectedInterfaces.length; i++) {
                    items.push(configGeneral.detectedInterfaces[i]);
                }
                if (configGeneral.cfg_networkInterface.length > 0 && items.indexOf(configGeneral.cfg_networkInterface) === -1) {
                    items.push(configGeneral.cfg_networkInterface);
                }
                return items;
            }
            currentIndex: {
                if (!configGeneral.cfg_networkInterface || configGeneral.cfg_networkInterface.length === 0) return 0;
                var idx = model.indexOf(configGeneral.cfg_networkInterface);
                return idx >= 0 ? idx : 0;
            }
            onActivated: function(idx) {
                configGeneral.cfg_networkInterface = (idx === 0) ? "" : String(model[idx]);
            }
            onEditTextChanged: {
                if (activeFocus) {
                    var trimmed = editText.trim();
                    if (trimmed === i18n("All active (auto)") || trimmed.length === 0) {
                        configGeneral.cfg_networkInterface = "";
                    } else if (/^[a-zA-Z0-9._-]{1,32}$/.test(trimmed)) {
                        configGeneral.cfg_networkInterface = trimmed;
                    }
                }
            }
        }

        QQC2.ComboBox {
            id: diskMountCombo
            Kirigami.FormData.label: i18n("Disk mount point:")
            editable: true
            model: {
                var items = configGeneral.detectedDisks.slice();
                if (configGeneral.cfg_diskMount.length > 0 && items.indexOf(configGeneral.cfg_diskMount) === -1) {
                    items.push(configGeneral.cfg_diskMount);
                }
                return items;
            }
            currentIndex: {
                var idx = model.indexOf(configGeneral.cfg_diskMount);
                return idx >= 0 ? idx : 0;
            }
            onActivated: function(idx) {
                if (idx >= 0 && idx < model.length) {
                    configGeneral.cfg_diskMount = String(model[idx]);
                }
            }
            onEditTextChanged: {
                if (activeFocus) {
                    var trimmed = editText.trim();
                    if (trimmed.length > 0 && trimmed.length <= 64) {
                        configGeneral.cfg_diskMount = trimmed;
                    }
                }
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Visual Alerts")
        }

        QQC2.CheckBox {
            id: enableAlertsCheck
            text: i18n("Highlight cards on high temperature, critical usage, or low battery")
        }

        QQC2.SpinBox {
            id: cpuAlertSpin
            Kirigami.FormData.label: i18n("CPU thermal alert:")
            enabled: enableAlertsCheck.checked
            from: 0
            to: 110
            stepSize: 5
            textFromValue: function(val) { return val === 0 ? i18n("Off") : (val + " °C"); }
            valueFromText: function(text) {
                var parsed = parseInt(text, 10);
                return isNaN(parsed) ? 85 : Math.max(0, Math.min(110, parsed));
            }
        }

        QQC2.SpinBox {
            id: gpuAlertSpin
            Kirigami.FormData.label: i18n("GPU thermal alert:")
            enabled: enableAlertsCheck.checked
            from: 0
            to: 110
            stepSize: 5
            textFromValue: function(val) { return val === 0 ? i18n("Off") : (val + " °C"); }
            valueFromText: function(text) {
                var parsed = parseInt(text, 10);
                return isNaN(parsed) ? 85 : Math.max(0, Math.min(110, parsed));
            }
        }
    }
}
