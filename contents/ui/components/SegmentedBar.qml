import QtQuick
import QtQuick.Layouts

RowLayout {
    id: segBar

    property real value: 0.0
    property int segments: 20
    property color accentColor: "#00f0ff"
    property color trackColor: Qt.rgba(1.0, 1.0, 1.0, 0.12)
    property color warningColor: "#ff9f00"
    property color criticalColor: "#ff2a6d"
    property bool dynamicColor: false

    spacing: segments > 22 ? 2 : 3
    implicitHeight: 8
    Layout.preferredHeight: 8

    readonly property int activeCount: Math.max(0, Math.min(segments, Math.round((Math.max(0.0, Math.min(100.0, value)) / 100.0) * segments)))

    Repeater {
        model: segBar.segments

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 1.5
            color: {
                if (index >= segBar.activeCount) {
                    return segBar.trackColor;
                }
                if (segBar.dynamicColor) {
                    var ratio = (index + 1) / segBar.segments;
                    if (ratio >= 0.90) return segBar.criticalColor;
                    if (ratio >= 0.75) return segBar.warningColor;
                }
                return segBar.accentColor;
            }

            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }
}
