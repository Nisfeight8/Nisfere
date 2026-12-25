import QtQuick
import QtQuick.Layouts
import qs.core

// A button with a word on it, and an icon if wanted. As wide as its content
// unless a layout gives it a width (Layout.fillWidth), so the same button
// sits in a toolbar or fills a dialog's row.
//
//   Plain    the style's button fill and outline; icon and word in the
//            theme's text color, the tone only under the pointer.
//   Primary  tinted in its tone: there is something to do (Pull 2, Push 1).
//   Solid    filled with its tone: the main action of a dialog (Apply,
//            Authenticate).
//
// checked shows a choice that is on (a toggle, one of a group), tinted like
// Primary but stronger. compact (30 px, caption font) fits rows and
// toolbars; off (36 px, body font) fits dialogs and forms.
Rectangle {
    id: root

    enum Variant {
        Plain,
        Primary,
        Solid
    }

    property real uiScale: 1.0
    property string icon: ""
    property string label: ""
    property color tone: Theme.selected
    property int variant: TextButton.Plain
    property bool checked: false
    property bool compact: true
    // loader-circle glyph, turning, and taps ignored while true, unless
    // loadingBlocksInteraction is off: for something that runs until
    // tapped again (scanning), where the tap stops it.
    property bool loading: false
    property bool loadingBlocksInteraction: true
    property string tooltipText: ""
    signal tapped

    readonly property bool _hovered: enabled && hover.hovered
    readonly property bool _solid: variant === TextButton.Solid
    readonly property bool _tinted: variant === TextButton.Primary || checked
    readonly property color _ink: {
        if (_solid)
            return Theme.accentText;
        if (_hovered)
            return Theme.hoverText(tone);
        return _tinted ? tone : Theme.foreground;
    }

    implicitHeight: (compact ? 30 : 36) * uiScale
    implicitWidth: row.implicitWidth + (compact ? 22 : 28) * uiScale
    radius: Theme.radiusButton
    opacity: enabled ? 1 : 0.45
    color: {
        if (_solid)
            return _hovered ? Qt.lighter(tone, 1.12) : tone;
        if (checked)
            return Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.20 : 0.30);
        if (_tinted)
            return _hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.28)) : Theme.buttonFill(tone, Qt.rgba(tone.r, tone.g, tone.b, Theme.enableWidgetBorders ? 0.14 : 0.22));
        return _hovered ? Theme.hoverFill(tone, Qt.rgba(tone.r, tone.g, tone.b, 0.10)) : Theme.buttonFill(Theme.selected, Theme.buttonColor);
    }
    border.width: _solid || _tinted || _hovered ? Theme.hoverBorderWidth : Theme.widgetBorderWidth
    border.color: _solid || _tinted || _hovered ? tone : Theme.borderColor

    Behavior on color {
        AnimColor {
            type: Anim.FastEffects
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - (root.compact ? 16 : 20) * root.uiScale)
        spacing: 6 * root.uiScale

        LucideIcon {
            id: glyph
            visible: root.icon !== "" || root.loading
            icon: root.loading ? "loader-circle" : root.icon
            size: (root.compact ? 14 : 16) * root.uiScale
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
            Layout.fillWidth: true
            visible: root.label !== ""
            color: root._ink
            elide: Text.ElideRight
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: (root.compact ? Theme.fontCaption : Theme.fontBody) * root.uiScale
            text: root.label
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: if (!root.loading || !root.loadingBlocksInteraction)
            root.tapped()
    }
    StyledToolTip {
        visible: root._hovered && root.tooltipText !== ""
        text: root.tooltipText
    }
}
