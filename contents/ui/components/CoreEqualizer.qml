import QtQuick
import QtQuick.Layouts

RowLayout {
    id: eq

    property var coreUsages: []
    property color accentColor: "#00f0ff"
    property color trackColor: Qt.rgba(1.0, 1.0, 1.0, 0.12)
    property color criticalColor: "#ff2a6d"

    spacing: coreUsages.length > 16 ? 2 : 3
    implicitHeight: 24

    Repeater {
        model: eq.coreUsages.length

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property real pct: Math.max(0.0, Math.min(100.0, Number(eq.coreUsages[index]) || 0.0))

            Rectangle {
                anchors.fill: parent
                radius: 1.5
                color: eq.trackColor
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(2, parent.height * (parent.pct / 100.0))
                radius: 1.5
                color: parent.pct >= 88.0 ? eq.criticalColor : eq.accentColor

                Behavior on height {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }
    }
}
