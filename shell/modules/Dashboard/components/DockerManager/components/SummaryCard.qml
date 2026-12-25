import QtQuick
import QtQuick.Layouts
import qs.core

// One figure of the Docker summary ("12 Running"); a click filters by it or
// opens its tab. Outlined in its color while its filter is on.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string value: ""
    property string label: ""
    property color tone: Theme.selected
    property bool active: false
    property string tooltipText: ""
    signal tapped

    implicitHeight: 52 * uiScale
    radius: Theme.radius
    // Without outlines the fill alone marks the active one.
    color: active ? Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.16 : 0.28) : hover.hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.08)) : Theme.cardColor
    border.width: active ? Theme.hoverBorderWidth : Theme.widgetBorderWidth
    border.color: active || hover.hovered ? tone : Theme.borderColor

    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12 * root.uiScale
        anchors.rightMargin: 10 * root.uiScale
        spacing: 10 * root.uiScale

        // The icon on a soft disc of its color.
        Rectangle {
            Layout.preferredWidth: 30 * root.uiScale
            Layout.preferredHeight: 30 * root.uiScale
            radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
            color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.16)

            LucideIcon {
                anchors.centerIn: parent
                icon: root.icon
                size: 16 * root.uiScale
                color: root.tone
            }
        }
        Column {
            Layout.fillWidth: true
            spacing: 0

            Text {
                color: Theme.foreground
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
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: root.tapped()
    }
    StyledToolTip {
        visible: hover.hovered && root.tooltipText !== ""
        text: root.tooltipText
    }
}
