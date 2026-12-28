import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configAppearance

    property alias cfg_widgetTitle: titleField.text
    property alias cfg_showUptime: showUptimeCheck.checked
    property string cfg_themePreset
    property alias cfg_followPlasmaAccent: followAccentCheck.checked
    property string cfg_accentColor
    property alias cfg_backgroundOpacity: opacitySlider.value
    property alias cfg_cornerRadius: radiusSpin.value
    property string cfg_meterStyle

    readonly property var accentPresets: [
        { name: "Cyber Cyan", hex: "#00f0ff" },
        { name: "Neon Magenta", hex: "#ff007f" },
        { name: "Emerald Matrix", hex: "#00ff9d" },
        { name: "Amber Pulse", hex: "#ff9f00" },
        { name: "Electric Violet", hex: "#a855f7" },
        { name: "Ice White", hex: "#e2e8f0" }
    ]

    ColorDialog {
        id: accentColorDialog
        title: i18n("Choose Accent Color")
        selectedColor: configAppearance.cfg_accentColor || "#00f0ff"
        onAccepted: {
            configAppearance.cfg_accentColor = selectedColor.toString();
        }
    }

    Kirigami.FormLayout {
        QQC2.TextField {
            id: titleField
            Kirigami.FormData.label: i18n("Widget title:")
            placeholderText: i18n("System Monitor")
            maximumLength: 40
        }

        QQC2.CheckBox {
            id: showUptimeCheck
            text: i18n("Show system uptime in header")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Theme & Colors")
        }

        QQC2.ComboBox {
            id: themePresetCombo
            Kirigami.FormData.label: i18n("Theme preset:")
            model: [
                { text: i18n("Cyberpunk Glass (Dark)"), value: "cyberpunk" },
                { text: i18n("OLED Pure Black"), value: "oled" },
                { text: i18n("Minimal Flat"), value: "minimal" },
                { text: i18n("Light Frosted Glass"), value: "light" }
            ]
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < model.length; i++) {
                    if (model[i].value === configAppearance.cfg_themePreset) return i;
                }
                return 0;
            }
            onActivated: function(idx) {
                if (idx >= 0 && idx < model.length) {
                    configAppearance.cfg_themePreset = model[idx].value;
                }
            }
        }

        QQC2.CheckBox {
            id: followAccentCheck
            text: i18n("Follow Plasma system accent color")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Accent color:")
            spacing: Kirigami.Units.smallSpacing
            enabled: !followAccentCheck.checked
            opacity: enabled ? 1.0 : 0.45

            Repeater {
                model: configAppearance.accentPresets

                QQC2.AbstractButton {
                    implicitWidth: 26
                    implicitHeight: 26
                    checkable: true
                    checked: (configAppearance.cfg_accentColor || "").toLowerCase() === modelData.hex
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: modelData.name + " (" + modelData.hex + ")"
                    onClicked: {
                        configAppearance.cfg_accentColor = modelData.hex;
                    }

                    contentItem: Rectangle {
                        radius: 13
                        color: modelData.hex
                        border.width: parent.checked ? 2 : 1
                        border.color: parent.checked ? Kirigami.Theme.textColor : Qt.rgba(1, 1, 1, 0.35)
                    }
                }
            }

            QQC2.Button {
                text: i18n("Custom...")
                icon.name: "color-picker"
                onClicked: {
                    accentColorDialog.selectedColor = configAppearance.cfg_accentColor || "#00f0ff";
                    accentColorDialog.open();
                }
            }
        }

        QQC2.Label {
            visible: !followAccentCheck.checked
            text: i18n("Current color:") + " " + (configAppearance.cfg_accentColor || "#00f0ff")
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Surface & Meters")
        }

        QQC2.ComboBox {
            id: meterStyleCombo
            Kirigami.FormData.label: i18n("Meter style:")
            model: [
                { text: i18n("Segmented LED Bars"), value: "segmented" },
                { text: i18n("Smooth Wave History Charts"), value: "wave" }
            ]
            textRole: "text"
            currentIndex: configAppearance.cfg_meterStyle === "wave" ? 1 : 0
            onActivated: function(idx) {
                configAppearance.cfg_meterStyle = (idx === 1) ? "wave" : "segmented";
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Background opacity:")
            spacing: Kirigami.Units.smallSpacing

            QQC2.Slider {
                id: opacitySlider
                from: 0.0
                to: 0.95
                stepSize: 0.01
                Layout.fillWidth: true
            }

            QQC2.Label {
                text: Math.round(opacitySlider.value * 100) + "%"
                Layout.minimumWidth: 42
                horizontalAlignment: Text.AlignRight
            }
        }

        QQC2.SpinBox {
            id: radiusSpin
            Kirigami.FormData.label: i18n("Corner radius:")
            from: 0
            to: 30
            stepSize: 1
            textFromValue: function(val) { return val + " px"; }
            valueFromText: function(text) {
                var parsed = parseInt(text, 10);
                return isNaN(parsed) ? 14 : Math.max(0, Math.min(30, parsed));
            }
        }
    }
}
