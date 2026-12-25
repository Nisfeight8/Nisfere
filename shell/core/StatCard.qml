import QtQuick
import QtQuick.Layouts
import qs.core

// One figure ("12 Running", "23% CPU"): an icon on a soft disc of its tone,
// the value and what it is, and its recent history under it when given.
// clickable: a click filters or sorts by it, and active outlines it in its
// tone while it does.
Card {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string value: ""
    property string label: ""
    property var history: []
    property bool clickable: true
    property string tooltipText: ""
    signal tapped

    readonly property bool _hasHistory: history.length > 1
    readonly property bool _hovered: clickable && hover.hovered

    implicitHeight: (_hasHistory ? 64 : 52) * uiScale
    clip: true
    color: active ? Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28) : _hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.08)) : Theme.cardColor
    border.color: active || _hovered ? tone : Theme.borderColor

    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    Sparkline {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Theme.widgetBorderWidth
        height: parent.height * 0.55
        visible: root._hasHistory
        values: root.history
        lineColor: root.tone
        lineWidth: 1.5 * root.uiScale
    }

    // Centered when it is only the figure; at the top over a history.
    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        y: root._hasHistory ? 10 * root.uiScale : (root.height - height) / 2
        spacing: 10 * root.uiScale

        Rectangle {
            Layout.preferredWidth: (root._hasHistory ? 28 : 30) * root.uiScale
            Layout.preferredHeight: Layout.preferredWidth
            radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
            color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.16)

            LucideIcon {
                anchors.centerIn: parent
                icon: root.icon
                size: (root._hasHistory ? 15 : 16) * root.uiScale
                color: root.tone
            }
        }
        Column {
            Layout.fillWidth: true
            spacing: 0

            Text {
                width: parent.width
                color: Theme.foreground
                elide: Text.ElideRight
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * root.uiScale
                text: root.value
            }
            Text {
                width: parent.width
                color: Theme.foregroundAlt
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                text: root.label
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        enabled: root.clickable
        onTapped: root.tapped()
    }
    StyledToolTip {
        visible: hover.hovered && root.tooltipText !== ""
        text: root.tooltipText
    }
}
