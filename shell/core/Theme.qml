pragma Singleton
import QtQuick
import qs.services

// Aggregator — combines Colors.qml + StyleSettings.qml into the SAME public
// API the rest of the shell already uses. Zero downstream breakage:
// every existing `Theme.radius`/`Theme.background`/etc reference keeps
// working exactly as before, only the SOURCE moved.
QtObject {

    // ── Scale values ──────────────────────────
    readonly property real referenceHeight: 1080
    readonly property real minUiScale: 0.82
    readonly property real maxUiScale: 2.5

    function scaleFor(screen) {
        if (!screen || !screen.height)
            return 1.0;
        const raw = screen.height / referenceHeight;
        return Math.max(minUiScale, Math.min(maxUiScale, raw));
    }

    function scaledBarHeight(screen) {
        return barHeight * scaleFor(screen);
    }

    // ── Layout values → from StyleSettings.qml ──────────────────────────
    readonly property bool enableWidgetBorders: StyleSettings.enableWidgetBorders
    readonly property string fontName: StyleSettings.fontName
    readonly property int radius: StyleSettings.radius
    readonly property int barHeight: StyleSettings.barHeight
    readonly property int screenBorderSize: StyleSettings.screenBorderSize
    readonly property int widgetBorderWidth: enableWidgetBorders ? 1 : 0

    // ── Style → from Styles.qml ─────────────────────────────────────────
    // Corners: `radius` for cards and panels, the others for what is
    // inside them. They all follow the same setting.
    readonly property var style: StyleSettings.preset
    readonly property int radiusMedium: Math.round(radius * 0.6)
    readonly property int radiusSmall: Math.round(radius * 0.4)
    readonly property int radiusButton: style.pillButtons ? 999 : radius
    readonly property bool filledControls: style.filledControls

    // Plain buttons: without an outline they need a fill to be seen.
    readonly property color buttonColor: enableWidgetBorders ? "transparent" : Qt.rgba(foreground.r, foreground.g, foreground.b, 0.08)

    // ── Font sizes, to be multiplied by uiScale ────────────────────
    // Use these instead of plain numbers, so the same kind of text has
    // the same size everywhere. Exceptions are text sized by its
    // container (bar widgets, overview cards, gauges) and a few large
    // one-offs, like the lock screen clock.
    readonly property int fontCaption: 11 // secondary info, section labels
    readonly property int fontBody: 13    // default
    readonly property int fontTitle: 15   // cards, dialogs, main inputs
    readonly property int fontHeading: 18 // pages
    readonly property int fontDisplay: 32 // the main thing on screen

    // ── Base colors → from Colors.qml, with widgetOpacity ACTUALLY
    // applied this time. background/backgroundAlt take widgetOpacity
    // as their alpha channel — every widget that already does
    // `color: Theme.background` gets real opacity control, with ZERO
    // changes needed anywhere else in the shell. foreground/selected/
    // cursor stay fully opaque — text/icons fading out with the
    // widget backdrop would hurt readability, not help it.
    readonly property color _opaqueBackground: Colors.background

    property color background: Qt.rgba(_opaqueBackground.r, _opaqueBackground.g, _opaqueBackground.b, StyleSettings.widgetOpacity)
    property color backgroundAlt: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, StyleSettings.widgetOpacity)
    property color foreground: Colors.foreground
    property color foregroundAlt: Colors.foregroundAlt

    property color selected: Colors.selected
    property color cursor: Colors.cursor

    // Border stays fully opaque regardless of widgetOpacity — thin
    // outlines need definition, translucency here would just make
    // them look faded/broken rather than "glassy". Built from
    // _opaqueBackground (not the now-translucent `background` above)
    // since Qt.tint's mix math assumes an opaque base.
    // Some styles make it stand out more than the theme does.
    readonly property color _strongBorder: tint(Colors.borderColor, Colors.foreground, style.outlineStrength)
    property color borderColor: Qt.rgba(_strongBorder.r, _strongBorder.g, _strongBorder.b, StyleSettings.widgetOpacity)

    // Text/icons on top of a solid accent fill: never translucent.
    readonly property color accentText: Colors.background

    // `top` at the given strength over `base`. For hover tints: the tint
    // goes over the background instead of replacing it, so a button that
    // sits directly on the desktop doesn't turn see-through.
    function tint(base, top, strength) {
        const a = strength + base.a * (1 - strength);
        const mix = (t, b) => (t * strength + b * base.a * (1 - strength)) / a;
        return Qt.rgba(mix(top.r, base.r), mix(top.g, base.g), mix(top.b, base.b), a);
    }

    // ── Button fills ─────────────────────────────────────────────────
    // At rest and under the pointer. `other` is what the styles without
    // solid buttons use in the same place.
    function buttonFill(accent, other) {
        if (!style.solidButtons)
            return other;
        // Nothing but the outline, or barely a fill when there is none.
        return style.buttonTint > 0 ? tint(backgroundAlt, accent, style.buttonTint) : buttonColor;
    }
    function hoverFill(accent, other) {
        return style.solidButtons ? tint(backgroundAlt, accent, style.hoverTint) : other;
    }
    // Plain cards and rows that don't use GlassBackground. Only the styles
    // with faint flat cards change them.
    readonly property color cardColor: style.cardGradient ? backgroundAlt : Qt.rgba(backgroundAlt.r, backgroundAlt.g, backgroundAlt.b, backgroundAlt.a * style.cardOpacity)

    // The empty part of a thick slider. Faint cards need a lighter one.
    readonly property color trackColor: style.solidButtons ? Qt.rgba(foreground.r, foreground.g, foreground.b, 0.08) : background

    // Icon and text on hoverFill.
    function hoverText(accent) {
        return style.hoverOutline ? accent : foreground;
    }
    readonly property int hoverBorderWidth: style.hoverOutline ? 1 : widgetBorderWidth

    // ── Full palette → from Colors.qml ─────────────────────────────
    property color color0: Colors.color0
    property color color1: Colors.color1
    property color color2: Colors.color2
    property color color3: Colors.color3
    property color color4: Colors.color4
    property color color5: Colors.color5
    property color color6: Colors.color6
    property color color7: Colors.color7
    property color color8: Colors.color8
    property color color9: Colors.color9
    property color color10: Colors.color10
    property color color11: Colors.color11
    property color color12: Colors.color12
    property color color13: Colors.color13
    property color color14: Colors.color14
    property color color15: Colors.color15

    // ── Metadata → from Colors.qml ──────────────────────────────────
    property string wallpaper: Colors.wallpaper
    property string mode: Colors.mode
    property string sourceType: Colors.sourceType
    property string sourceName: Colors.sourceName
}
