import QtQuick

Item {
    id: thermalBar

    property real tempC: 0.0
    property real maxTempC: 100.0
    property color accentColor: "#00f0ff"
    property color trackColor: Qt.rgba(1.0, 1.0, 1.0, 0.12)

    implicitHeight: 6

    readonly property real normalized: {
        var denom = maxTempC > 0.0 ? maxTempC : 100.0;
        var val = Number(tempC);
        if (!isFinite(val)) return 0.0;
        return Math.max(0.0, Math.min(1.0, val / denom));
    }

    // Track background
    Rectangle {
        anchors.fill: parent
        color: thermalBar.trackColor
        radius: height / 2
    }

    // True-scale clipped gradient: 40°C stays cool accent, 70°C amber, 85°C+ crimson/magenta
    Item {
        id: fillClip
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.max(0, thermalBar.width * thermalBar.normalized)
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            width: thermalBar.width
            height: thermalBar.height
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: thermalBar.accentColor }
                GradientStop { position: 0.55; color: thermalBar.accentColor }
                GradientStop { position: 0.72; color: "#ff9f00" }
                GradientStop { position: 0.90; color: "#ff2a6d" }
                GradientStop { position: 1.0; color: "#ff0055" }
            }
        }
    }
}
