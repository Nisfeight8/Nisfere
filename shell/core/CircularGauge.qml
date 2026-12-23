import QtQuick
import QtQuick.Layouts
import qs.core

Item {
    id: root

    property real animatedValue: 0.0
    readonly property real centerX: width / 2
    readonly property real centerY: height / 2
    readonly property real circleRadius: (effectiveSize / 2) - (dynamicStrokeWidth / 2)
    readonly property real dynamicStrokeWidth: Math.max(4, effectiveSize * 0.08)
    readonly property real effectiveSize: Math.min(width, height)
    property string mainText: "0"
    property color progressColor: Theme.selected
    property string sideTextSubtitle: "Usage"
    property string sideTextTitle: "0%"
    // Set false to hide the corner label entirely (e.g. for timers/
    // countdowns where a "usage %" style side label doesn't make sense).
    property bool showSideText: true
    property string subText: "Metric"
    property color trackColor: Theme.backgroundAlt
    property real value: 0.0

    implicitHeight: 120
    implicitWidth: 120

    Behavior on animatedValue {
        id: valueBehavior
        Anim {
            type: Anim.DataReveal
        }
    }

    onValueChanged: animatedValue = value

    Component.onCompleted: {
        // Skip the fill-from-zero reveal on initial mount — only
        // animate genuine value CHANGES afterwards. Otherwise every
        // time this gauge gets lazily re-loaded (e.g. inside a panel
        // that opens/closes via a Loader), it replays the same "count
        // up from zero" animation even when the value hasn't changed
        // at all since the last time it was visible.
        valueBehavior.enabled = false;
        animatedValue = value;
        valueBehavior.enabled = true;
    }

    // Drawn the way the style draws values (see MeterRing); in the
    // "text" style, as block characters under the numbers instead.
    readonly property bool _text: Theme.style.meter === "text"

    // In Material, a shape of Material 3 Expressive behind the numbers,
    // in a soft tone of the gauge's color, turning slowly.
    property string shape: "cookie9"

    MaterialShape {
        anchors.centerIn: parent
        visible: Theme.style.meter === "wavy"
        width: root.effectiveSize * 0.62
        height: width
        shape: root.shape
        color: Qt.rgba(root.progressColor.r, root.progressColor.g, root.progressColor.b, 0.16)
        spinning: true
    }

    MeterRing {
        anchors.fill: parent
        visible: !root._text
        value: root.animatedValue
        color: root.progressColor
        trackColor: root.trackColor
        thickness: root.dynamicStrokeWidth
    }

    Column {
        anchors.centerIn: parent
        visible: root._text
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.foreground
            font.family: bar.fontFamily
            font.pixelSize: root.effectiveSize * 0.09
            opacity: 0.6
            text: root.subText.toLowerCase()
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.foreground
            font.family: bar.fontFamily
            font.pixelSize: root.effectiveSize * 0.2
            text: root.mainText
        }
        MeterText {
            id: bar
            anchors.horizontalCenter: parent.horizontalCenter
            value: root.animatedValue
            color: root.progressColor
            cells: 8
            pixelSize: root.effectiveSize * 0.1
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.showSideText
            color: Theme.foreground
            font.family: bar.fontFamily
            font.pixelSize: root.effectiveSize * 0.08
            opacity: 0.6
            text: root.sideTextTitle + " " + root.sideTextSubtitle.toLowerCase()
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: !root._text
        spacing: -root.effectiveSize * 0.02

        Text {
            Layout.alignment: Qt.AlignHCenter
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: root.effectiveSize * 0.22
            text: root.mainText
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            color: Theme.foreground
            font.pixelSize: root.effectiveSize * 0.09
            opacity: 0.6
            text: root.subText
        }
    }

    ColumnLayout {
        visible: root.showSideText && !root._text
        spacing: -2
        x: root.centerX + (root.circleRadius * 0.707)
        y: root.centerY + (root.circleRadius * 0.707) - (height / 2)

        Text {
            Layout.alignment: Qt.AlignHCenter
            color: Theme.foreground
            font.bold: true
            font.pixelSize: root.effectiveSize * 0.10
            text: root.sideTextTitle
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            color: Theme.foreground
            font.pixelSize: root.effectiveSize * 0.08
            opacity: 0.6
            text: root.sideTextSubtitle
        }
    }
}
