import QtQuick
import QtQuick.Layouts
import qs.core

// A compact button with a word on it, as wide as its icon and word (Pull,
// Push, Commit). NavTile is the one that fills a given width; this one sizes
// itself, so it sits in a row of other controls. Plain ones take the
// style's button fill and outline; a primary one is tinted in its tone, to
// say there is something to do. Icon and word in the theme's text color,
// the tone only under the pointer, so they read on every style.
Rectangle {
    id: root

    property real uiScale: 1.0
    property string icon: ""
    property string label: ""
    property color tone: Theme.selected
    property bool primary: false
    // loader-circle glyph, turning, and taps ignored while true.
    property bool loading: false
    property string tooltipText: ""
    signal tapped

    readonly property bool _hovered: enabled && hover.hovered
    readonly property color _ink: _hovered ? Theme.hoverText(tone) : primary ? tone : Theme.foreground

    implicitHeight: 30 * uiScale
    implicitWidth: row.implicitWidth + 22 * uiScale
    radius: Theme.radiusButton
    opacity: enabled ? 1 : 0.45
    color: {
        if (primary)
            return _hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.28)) : Theme.buttonFill(tone, Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.14 : 0.22));
        return _hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.10)) : Theme.buttonFill(Theme.selected, Theme.buttonColor);
    }
    border.width: primary || _hovered ? Theme.hoverBorderWidth : Theme.widgetBorderWidth
    border.color: primary || _hovered ? tone : Theme.borderColor

    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6 * root.uiScale

        LucideIcon {
            id: glyph
            visible: root.icon !== ""
            icon: root.loading ? "loader-circle" : root.icon
            size: 14 * root.uiScale
            color: root._ink
            RotationAnimation on rotation {
                running: root.loading
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                onRunningChanged: if (!running)
                    glyph.rotation = 0
            }
        }
        Text {
            visible: root.label !== ""
            color: root._ink
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            text: root.label
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: if (!root.loading)
            root.tapped()
    }
    StyledToolTip {
        visible: root._hovered && root.tooltipText !== ""
        text: root.tooltipText
    }
}
