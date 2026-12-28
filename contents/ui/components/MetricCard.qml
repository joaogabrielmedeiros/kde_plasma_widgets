import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: card

    property string iconName: ""
    property string title: ""
    property string subtitle: ""
    property color accentColor: "#00f0ff"
    property color cardBgColor: Qt.rgba(1.0, 1.0, 1.0, 0.025)
    property color cardBorderColor: Qt.rgba(1.0, 1.0, 1.0, 0.07)
    property color secondaryTextColor: "#a0aec0"
    property color alertColor: "#ff2a6d"
    property bool alertActive: false
    property bool interactive: false
    property string hoverToolTip: ""

    signal clicked()

    default property alias content: bodyLayout.data

    color: alertActive
           ? Qt.rgba(alertColor.r, alertColor.g, alertColor.b, 0.08)
           : (hoverArea.containsMouse && interactive
              ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.06)
              : cardBgColor)
    border.color: alertActive
                  ? Qt.rgba(alertColor.r, alertColor.g, alertColor.b, pulseOpacity)
                  : (hoverArea.containsMouse && interactive
                     ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.35)
                     : cardBorderColor)
    border.width: alertActive ? 1.5 : 1
    radius: 8

    property real pulseOpacity: 0.75

    SequentialAnimation on pulseOpacity {
        running: card.alertActive
        loops: Animation.Infinite
        NumberAnimation { from: 0.35; to: 0.95; duration: 750; easing.type: Easing.InOutSine }
        NumberAnimation { from: 0.95; to: 0.35; duration: 750; easing.type: Easing.InOutSine }
    }

    Behavior on color { ColorAnimation { duration: 180 } }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: card.interactive
        enabled: card.interactive
        cursorShape: card.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: card.clicked()
    }

    ColumnLayout {
        id: bodyLayout
        anchors.fill: parent
        anchors.margins: 10
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Kirigami.Icon {
                visible: card.iconName.length > 0
                source: card.iconName
                implicitWidth: 14
                implicitHeight: 14
                color: card.alertActive ? card.alertColor : card.accentColor
                isMask: true
            }

            Text {
                text: card.title
                color: card.alertActive ? card.alertColor : card.accentColor
                font.bold: true
                font.pixelSize: 11
                font.family: "Noto Sans, Arial, sans-serif"
                elide: Text.ElideRight
                Layout.fillWidth: card.subtitle.length === 0
            }

            Text {
                visible: card.subtitle.length > 0
                text: card.subtitle
                color: card.alertActive ? card.alertColor : card.secondaryTextColor
                font.pixelSize: 10
                font.family: "Noto Sans, Arial, sans-serif"
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignRight
                Layout.fillWidth: true
            }
        }
    }
}
