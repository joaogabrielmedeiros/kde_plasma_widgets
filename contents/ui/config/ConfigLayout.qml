import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configLayout

    property string cfg_layoutMode
    property string cfg_cardOrder
    property bool cfg_showNetwork
    property bool cfg_showCpu
    property bool cfg_showRam
    property bool cfg_showGpu
    property bool cfg_showVram
    property bool cfg_showDisk
    property bool cfg_showBattery

    readonly property var defaultOrder: ["network", "cpu", "ram", "gpu", "vram", "disk", "battery"]

    function cardMeta(key) {
        if (key === "network") return { title: i18n("Network (Download / Upload)"), icon: "network-wired" };
        if (key === "cpu") return { title: i18n("CPU (Usage, Frequency & Temp)"), icon: "cpu" };
        if (key === "ram") return { title: i18n("RAM & Swap Memory"), icon: "memory" };
        if (key === "gpu") return { title: i18n("GPU (Usage, Temp, Power & Fan)"), icon: "video-card" };
        if (key === "vram") return { title: i18n("VRAM (GPU Memory)"), icon: "video-card" };
        if (key === "disk") return { title: i18n("Disk (Space, I/O & NVMe Temp)"), icon: "drive-harddisk" };
        if (key === "battery") return { title: i18n("Battery (Auto-hidden on desktops)"), icon: "battery" };
        return { title: key, icon: "utilities-system-monitor" };
    }

    function isCardVisible(key) {
        if (key === "network") return cfg_showNetwork;
        if (key === "cpu") return cfg_showCpu;
        if (key === "ram") return cfg_showRam;
        if (key === "gpu") return cfg_showGpu;
        if (key === "vram") return cfg_showVram;
        if (key === "disk") return cfg_showDisk;
        if (key === "battery") return cfg_showBattery;
        return true;
    }

    function setCardVisible(key, visible) {
        if (key === "network") cfg_showNetwork = visible;
        else if (key === "cpu") cfg_showCpu = visible;
        else if (key === "ram") cfg_showRam = visible;
        else if (key === "gpu") cfg_showGpu = visible;
        else if (key === "vram") cfg_showVram = visible;
        else if (key === "disk") cfg_showDisk = visible;
        else if (key === "battery") cfg_showBattery = visible;
    }

    readonly property var orderedKeys: {
        var raw = String(cfg_cardOrder || "").split(",");
        var seen = {};
        var result = [];
        for (var i = 0; i < raw.length; i++) {
            var k = raw[i].trim().toLowerCase();
            if (defaultOrder.indexOf(k) !== -1 && !seen[k]) {
                seen[k] = true;
                result.push(k);
            }
        }
        for (var j = 0; j < defaultOrder.length; j++) {
            if (!seen[defaultOrder[j]]) {
                result.push(defaultOrder[j]);
            }
        }
        return result;
    }

    function moveCard(idx, delta) {
        var list = orderedKeys.slice();
        var target = idx + delta;
        if (target < 0 || target >= list.length) return;
        var tmp = list[idx];
        list[idx] = list[target];
        list[target] = tmp;
        cfg_cardOrder = list.join(",");
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: layoutModeCombo
            Kirigami.FormData.label: i18n("Layout mode:")
            model: [
                { text: i18n("Auto (Responsive to widget size)"), value: "auto" },
                { text: i18n("Vertical (1 Column)"), value: "vertical" },
                { text: i18n("Grid (2 Columns)"), value: "grid" },
                { text: i18n("Horizontal (HUD Bar)"), value: "horizontal" }
            ]
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < model.length; i++) {
                    if (model[i].value === configLayout.cfg_layoutMode) return i;
                }
                return 0;
            }
            onActivated: function(idx) {
                if (idx >= 0 && idx < model.length) {
                    configLayout.cfg_layoutMode = model[idx].value;
                }
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Visible Cards & Display Order")
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: configLayout.orderedKeys

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    readonly property var meta: configLayout.cardMeta(modelData)

                    QQC2.CheckBox {
                        checked: configLayout.isCardVisible(modelData)
                        onToggled: configLayout.setCardVisible(modelData, checked)
                    }

                    Kirigami.Icon {
                        source: parent.meta.icon
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: Kirigami.Units.iconSizes.small
                    }

                    QQC2.Label {
                        text: parent.meta.title
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    QQC2.ToolButton {
                        icon.name: "arrow-up"
                        enabled: index > 0
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.text: i18n("Move up")
                        onClicked: configLayout.moveCard(index, -1)
                    }

                    QQC2.ToolButton {
                        icon.name: "arrow-down"
                        enabled: index < configLayout.orderedKeys.length - 1
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.text: i18n("Move down")
                        onClicked: configLayout.moveCard(index, 1)
                    }
                }
            }

            QQC2.Button {
                text: i18n("Reset Default Order")
                icon.name: "edit-undo"
                Layout.topMargin: Kirigami.Units.smallSpacing
                onClicked: {
                    configLayout.cfg_cardOrder = configLayout.defaultOrder.join(",");
                }
            }
        }
    }
}
