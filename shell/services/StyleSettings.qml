pragma Singleton
import QtQuick
import Quickshell

import qs.core
import qs.services

// General (non-color) style settings, actively consumed by the shell
// today. radius/fontName come from ThemeState.shared (Hyprland
// needs them too); everything else comes from ThemeState.shell
// (Quickshell-only knobs).
//
// A future settings UI does NOT need an escape hatch here — it can
// read ThemeState.shared / .shell / .hyprland directly, and write
// via ThemeActions.setSetting(key, value, scope). This file only
// exists to expose the small, named subset the shell's widgets
// actually bind to.
Singleton {
    id: root

    // Which of Styles.presets is active, see Styles.qml.
    property string style: Styles.fallback
    readonly property var preset: Styles.get(style)

    // Defaults match what Theme.qml used to hardcode directly.
    property bool enableWidgetBorders: true
    // "auto" for the theme's own, or the name of a color in Theme. Kept as
    // a name, so it follows the palette when the theme changes.
    property string outlineColor: "auto"
    property string fontName: "Noto Nerd Font"
    property int radius: 20
    // "full", or "islands" for a bar in separate floating pieces.
    property string barStyle: "full"
    property int barHeight: 50

    // Shapes morph when the style changes, but not while starting up.
    property bool _ready: false
    Behavior on radius {
        enabled: root._ready
        Anim {
            type: Anim.Standard
        }
    }
    property int padding: 6
    property int screenBorderSize: 10

    // General widget opacity (background/backgroundAlt alpha).
    // Deliberately a SINGLE value, not an active/inactive pair like
    // Hyprland's — the shell doesn't have a "focused window" concept
    // for its own widgets/drawers, so one value is all that makes
    // sense here even though it shares the same state.json with
    // Hyprland's own (separate, hyprland-scoped) opacityActive/
    // opacityInactive/opacityFullscreen.
    property real widgetOpacity: 1.0

    function _update() {
        const shared = ThemeState.shared;
        const shell = ThemeState.shell;

        if (shared.fontName !== undefined) root.fontName = shared.fontName;
        if (shared.radius !== undefined) root.radius = shared.radius;

        if (shell.style !== undefined) root.style = shell.style;
        if (shell.enableWidgetBorders !== undefined) root.enableWidgetBorders = shell.enableWidgetBorders;
        if (shell.outlineColor !== undefined) root.outlineColor = shell.outlineColor;
        if (shell.barStyle !== undefined) root.barStyle = shell.barStyle;
        if (shell.barHeight !== undefined) root.barHeight = shell.barHeight;
        if (shell.padding !== undefined) root.padding = shell.padding;
        if (shell.screenBorderSize !== undefined) root.screenBorderSize = shell.screenBorderSize;
        if (shell.widgetOpacity !== undefined) root.widgetOpacity = shell.widgetOpacity;
    }

    Component.onCompleted: {
        _update();
        Qt.callLater(() => root._ready = true);
    }

    property Connections connections: Connections {
        target: ThemeState
        function onSharedChanged() {
            root._update();
        }
        function onShellChanged() {
            root._update();
        }
    }
}
