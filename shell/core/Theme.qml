pragma Singleton
import QtQuick
import qs.services

// Aggregator — combines Colors.qml + StyleSettings.qml into the SAME public
// API the rest of the shell already uses. Zero downstream breakage:
// every existing `Theme.radius`/`Theme.background`/etc reference keeps
// working exactly as before, only the SOURCE moved.
QtObject {
    id: root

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

    // The strip along one side that belongs to the bar. Drawers and popups
    // start right next to it.
    function scaledBarHeight(screen) {
        return floatingBar ? islandHeight(screen) + edgeGap * 2 : barHeight * scaleFor(screen);
    }
    function barWidgetHeight(screen) {
        return (barHeight - 15) * scaleFor(screen);
    }

    // ── Floating bar ────────────────────────────────────────────────────
    // The bar splits into islands, the frame around the screen goes away,
    // and the panels float too instead of growing out of them.
    readonly property bool floatingBar: StyleSettings.barStyle === "islands"
    // Between the screen's edges, the islands and the panels.
    readonly property int edgeGap: floatingBar ? Math.max(4, screenBorderSize) : screenBorderSize
    function islandHeight(screen) {
        return (barHeight - 8) * scaleFor(screen);
    }

    // ── Where things are ────────────────────────────────────────────────
    readonly property int barEdge: ScreenLayouts.current.bar
    readonly property bool barVertical: barEdge === Qt.LeftEdge || barEdge === Qt.RightEdge
    // How far from a side of the screen the panels start: after the bar
    // where it is, after the frame everywhere else.
    function edgeInset(edge, screen) {
        return edge === barEdge ? scaledBarHeight(screen) : edgeGap;
    }

    // ── Layout values → from StyleSettings.qml ──────────────────────────
    readonly property bool enableWidgetBorders: StyleSettings.enableWidgetBorders
    readonly property string fontName: StyleSettings.fontName
    readonly property int radius: StyleSettings.radius
    readonly property int barHeight: StyleSettings.barHeight
    readonly property int screenBorderSize: StyleSettings.screenBorderSize
    // The outline of what floats on its own: panels, popups, the bar, the
    // screen's frame.
    readonly property int widgetBorderWidth: enableWidgetBorders ? style.lineWidth : 0
    // The outline of what sits inside those (cards, fields, buttons): a
    // pixel thinner where the style draws thick lines, so what holds
    // something stands out from what it holds.
    readonly property int innerLineWidth: style.lineWidth > 1 ? style.lineWidth - 1 : style.lineWidth
    readonly property int innerBorderWidth: enableWidgetBorders ? innerLineWidth : 0

    // ── Style → from Styles.qml ─────────────────────────────────────────
    // Corners: `radius` for cards and panels, the others for what is
    // inside them. They all follow the same setting.
    readonly property var style: StyleSettings.preset
    readonly property int radiusMedium: Math.round(radius * 0.6)
    readonly property int radiusSmall: Math.round(radius * 0.4)
    readonly property int radiusButton: style.pillButtons ? 999 : radius
    readonly property bool filledControls: style.filledControls
    // For what is round at the ends, unless the style is a square one.
    function roundEnds(size) {
        return style.squareControls ? Math.min(radius, size / 2) : size / 2;
    }
    // A see-through tint of a color, for what is picked or lit (an active
    // card, a tag). Without outlines the fill alone has to show it, so it
    // is stronger there.
    function wash(c, strength) {
        return Qt.rgba(c.r, c.g, c.b, enableWidgetBorders ? strength : strength * 1.6);
    }
    // Behind the row the pointer or the arrow keys are on, in a list: the
    // same in every list, so the one you are on is plain to see.
    readonly property color litFill: wash(selected, 0.16)
    // Behind a see-through card the light and the shadow would show through.
    readonly property int glow: StyleSettings.widgetOpacity < 1 ? 0 : style.glow
    readonly property int softShadow: StyleSettings.widgetOpacity < 1 ? 0 : style.softShadow
    // How far past its edges a surface draws either of them.
    readonly property int haloReach: Math.max(glow, softShadow)
    readonly property color softShadowColor: Qt.rgba(0, 0, 0, mode === "light" ? 0.2 : 0.55)
    readonly property int hardShadow: StyleSettings.widgetOpacity < 1 ? 0 : style.hardShadow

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

    // Outlines, in the color the user picked (Settings > Appearance) or
    // the theme's own, which some styles make stand out more. They stay
    // mostly solid on see-through panels: thin lines need definition.
    readonly property var outlineColors: ["auto", "selected", "foreground", "color1", "color2", "color3", "color4", "color5", "color6"]
    function outlineFor(preset) {
        const picked = StyleSettings.outlineColor;
        if (picked !== "auto" && outlineColors.includes(picked))
            return tint(Colors.borderColor, root[picked], 0.6);
        return tint(tint(Colors.borderColor, Colors.foreground, preset.outlineStrength), Colors.selected, preset.outlineAccent);
    }
    readonly property real _lineOpacity: Math.max(StyleSettings.widgetOpacity, 0.75)
    readonly property color _outline: outlineFor(style)
    property color borderColor: Qt.rgba(_outline.r, _outline.g, _outline.b, _lineOpacity)
    // Separators and other neutral lines, always in the theme's color.
    readonly property color dividerColor: Qt.rgba(Colors.borderColor.r, Colors.borderColor.g, Colors.borderColor.b, _lineOpacity)

    // The second color of the styles in two colors: the accent turned a
    // little around the color wheel, towards violet, like the colors of an
    // aurora. The window borders get the same from
    // daemon/services/color_utils.py:partner_color.
    readonly property color accent2: partnerColor(selected, Colors.color5)
    function partnerColor(base, fallback) {
        // Grey has no place on the wheel.
        if (base.hslSaturation < 0.15)
            return fallback;
        // The shortest way to violet, at most a tenth of the wheel. Violet
        // itself goes to blue.
        const violet = 0.72;
        const way = ((violet - base.hslHue + 1.5) % 1) - 0.5;
        const turn = Math.abs(way) < 0.03 ? -0.12 : Math.max(-0.1, Math.min(0.1, way));
        return Qt.hsla((base.hslHue + turn + 1) % 1, base.hslSaturation, base.hslLightness, base.a);
    }
    readonly property color glowColor: Qt.rgba(selected.r, selected.g, selected.b, mode === "light" ? 0.45 : 0.55)
    // Darker than the accent, which can be almost the color of the lines.
    readonly property color shadowColor: tint(selected, mode === "light" ? Colors.foreground : Colors.background, mode === "light" ? 0.15 : 0.45)

    // Anything that opens over other content: see-through, the two would
    // be hard to tell apart.
    readonly property color popupColor: Qt.rgba(Colors.backgroundAlt.r, Colors.backgroundAlt.g, Colors.backgroundAlt.b, Math.max(StyleSettings.widgetOpacity, 0.96))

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
    // Plain cards and rows that don't use TileBackground. Only the styles
    // with faint flat cards change them.
    readonly property color cardColor: style.cardGradient ? backgroundAlt : Qt.rgba(backgroundAlt.r, backgroundAlt.g, backgroundAlt.b, backgroundAlt.a * style.cardOpacity)

    // The empty part of a thick slider. Faint cards need a lighter one.
    readonly property color trackColor: style.solidButtons ? Qt.rgba(foreground.r, foreground.g, foreground.b, 0.08) : background

    // Icon and text on hoverFill.
    function hoverText(accent) {
        return style.hoverOutline ? accent : foreground;
    }
    readonly property int hoverBorderWidth: style.hoverOutline ? innerLineWidth : innerBorderWidth
    // An outline that has to show in every style, even those without
    // outlines: a field with the keys, what is picked, an avatar's ring.
    readonly property int strongBorderWidth: Math.max(2, style.lineWidth)

    // Laid over the desktop behind a dialog or an overview, so what is on
    // top stands out on any wallpaper: darker in dark themes, lighter in
    // light ones. Used with an opacity.
    readonly property color scrim: mode === "light" ? "white" : "black"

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
