import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configAppearance

    property alias cfg_widgetTitle: titleField.text
    property string cfg_accentColor
    property alias cfg_backgroundOpacity: opacitySlider.value
    property alias cfg_cornerRadius: radiusSpin.value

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
        title: "Escolher cor de destaque"
        selectedColor: configAppearance.cfg_accentColor || "#00f0ff"
        onAccepted: {
            configAppearance.cfg_accentColor = selectedColor.toString();
        }
    }

    Kirigami.FormLayout {
        QQC2.TextField {
            id: titleField
            Kirigami.FormData.label: "Título do widget:"
            placeholderText: "System Monitor"
            maximumLength: 40
        }

        RowLayout {
            Kirigami.FormData.label: "Cor de destaque:"
            spacing: Kirigami.Units.smallSpacing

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
                text: "Personalizar..."
                icon.name: "color-picker"
                onClicked: {
                    accentColorDialog.selectedColor = configAppearance.cfg_accentColor || "#00f0ff";
                    accentColorDialog.open();
                }
            }
        }

        QQC2.Label {
            text: "Cor atual: " + (configAppearance.cfg_accentColor || "#00f0ff")
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }

        RowLayout {
            Kirigami.FormData.label: "Opacidade do fundo:"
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
            Kirigami.FormData.label: "Raio das bordas:"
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
