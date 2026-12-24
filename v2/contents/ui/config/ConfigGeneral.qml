import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configGeneral

    property int cfg_updateInterval
    property alias cfg_showNetwork: showNetworkCheck.checked
    property alias cfg_showCpu: showCpuCheck.checked
    property alias cfg_showRam: showRamCheck.checked
    property alias cfg_showGpu: showGpuCheck.checked
    property alias cfg_showVram: showVramCheck.checked
    property string cfg_tempUnit
    property string cfg_gpuVendor
    property alias cfg_gpuIndex: gpuIndexSpin.value
    property alias cfg_networkInterface: netIfaceField.text

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: intervalSpin
            Kirigami.FormData.label: "Intervalo de atualização:"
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
            Kirigami.FormData.label: "Unidade de temperatura:"
            model: ["Celsius (°C)", "Fahrenheit (°F)"]
            currentIndex: configGeneral.cfg_tempUnit === "F" ? 1 : 0
            onActivated: function(idx) {
                configGeneral.cfg_tempUnit = (idx === 1) ? "F" : "C";
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Seções visíveis"
        }

        QQC2.CheckBox {
            id: showNetworkCheck
            text: "Rede (Download / Upload)"
        }

        QQC2.CheckBox {
            id: showCpuCheck
            text: "CPU (Uso e Temperatura)"
        }

        QQC2.CheckBox {
            id: showRamCheck
            text: "Memória RAM"
        }

        QQC2.CheckBox {
            id: showGpuCheck
            text: "GPU (Uso e Temperatura)"
        }

        QQC2.CheckBox {
            id: showVramCheck
            text: "VRAM (Memória da GPU)"
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: "Sensores"
        }

        QQC2.ComboBox {
            id: gpuVendorCombo
            Kirigami.FormData.label: "Fabricante da GPU:"
            model: [
                { text: "Automático (NVIDIA / AMD / Intel)", value: "auto" },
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
            Kirigami.FormData.label: "Índice da GPU:"
            from: 0
            to: 7
            stepSize: 1
        }

        QQC2.TextField {
            id: netIfaceField
            Kirigami.FormData.label: "Interface de rede:"
            placeholderText: "Todas (exceto loopback)"
            maximumLength: 32
            validator: RegularExpressionValidator {
                regularExpression: /^[a-zA-Z0-9._-]{0,32}$/
            }
        }

        QQC2.Label {
            text: "Deixe em branco para somar todas as interfaces ativas (ex.: enp5s0, wlp4s0)."
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
}
