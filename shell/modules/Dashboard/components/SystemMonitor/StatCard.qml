import QtQuick
import QtQuick.Layouts
import qs.core

// One figure of the system ("23% CPU"), with its recent history under it
// when there is one. A click can sort the list by it; outlined in its color
// while it does.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string value: ""
    property string label: ""
    property color tone: Theme.selected
    property var history: []
    property bool active: false
    property bool clickable: false
    property string tooltipText: ""
    signal tapped

    implicitHeight: 64 * uiScale
    radius: Theme.radius
    clip: true
    // Without outlines the fill alone marks the active one.
    color: active ? Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28) : clickable && hover.hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.08)) : Theme.cardColor
    border.width: active ? Theme.hoverBorderWidth : Theme.widgetBorderWidth
    border.color: active || (clickable && hover.hovered) ? tone : Theme.borderColor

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
        visible: root.history.length > 1
        values: root.history
        lineColor: root.tone
        lineWidth: 1.5 * root.uiScale
    }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 12 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        anchors.topMargin: 10 * root.uiScale
        spacing: 10 * root.uiScale

        // The icon on a soft disc of its color.
        Rectangle {
            Layout.preferredWidth: 28 * root.uiScale
            Layout.preferredHeight: 28 * root.uiScale
            radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
            color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.16)

            LucideIcon {
                anchors.centerIn: parent
                icon: root.icon
                size: 15 * root.uiScale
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
