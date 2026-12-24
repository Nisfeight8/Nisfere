pragma Singleton
import QtQuick
import Quickshell

import qs.services

// Fires theme-related commands at the daemon (wallpaper, colors,
// mode, settings) and caches the two lists that ONLY the daemon
// knows about — available wallpapers/themes, which come from
// directory scans, not from state.json.
//
// Deliberately does NOT track current theme state (colors, mode,
// wallpaper, style settings) — ThemeState.qml already watches
// state.json directly via FileView and reacts instantly to ANY
// change, whether it came from this shell, Hyprland, the daemon's
// own toggle_mode, or anything else. Round-tripping through the
// socket to re-fetch that same state after every action would just
// be a second, slower, less-reliable copy of the same data.
Singleton {
    id: root

    property var wallpapers: []
    property var themes: []

    // ── Signals ──────────────────────────────────────────────────
    signal wallpaperSet(bool success, string path)
    signal themeSet(bool success, string name)
    signal wallpapersLoaded(var list)
    signal themesLoaded(var list)
    signal settingUpdated(bool success, string key, string scope)
    signal chromaSettingUpdated(bool success, string key, var value, bool reapplied)

    Component.onCompleted: {
        SocketService.messageReceived.connect(_handleMessage);
    }

    // ── Incoming message router ───────────────────────────────────
    function _handleMessage(type, payload) {
        switch (type) {
        case "theme_applied":
            // set_wallpaper response has "wallpaper"; set_colors has "theme"
            if (payload.wallpaper !== undefined)
                root.wallpaperSet(payload.success ?? false, payload.wallpaper);
            else
                root.themeSet(payload.success ?? false, payload.theme ?? "");
            break;
        case "wallpapers_list":
            root.wallpapers = payload.wallpapers ?? [];
            root.wallpapersLoaded(root.wallpapers);
            break;
        case "themes_list":
            root.themes = payload.themes ?? [];
            root.themesLoaded(root.themes);
            break;
        case "setting_updated":
            root._settingAnswered();
            root.settingUpdated(payload.success ?? false, payload.key ?? "", payload.scope ?? "shared");
            break;
        case "settings_updated":
            root._settingAnswered();
            break;
        case "chroma_setting_updated":
            root._settingAnswered();
            root.chromaSettingUpdated(payload.success ?? false, payload.key ?? "", payload.value, payload.reapplied ?? false);
            break;
        case "error":
            if (payload.action === "set_setting" || payload.action === "set_settings" || payload.action === "set_chroma_setting")
                root._settingAnswered();
            console.warn("ThemeActions: daemon error for action '" + (payload.action ?? "?") + "':", payload.error);
            break;
        }
    }

    // ── Wallpaper actions ────────────────────────────────────────
    function setWallpaper(path, applyColors, mode) {
        SocketService.sendCommand("theme", "set_wallpaper", {
            wallpaper_path: path,
            apply_colors: applyColors,
            mode: mode ?? "dark"
        });
    }

    function previewWallpaper(path) {
        SocketService.sendCommand("theme", "preview_wallpaper", {
            wallpaper_path: path
        });
    }

    // ── Color theme actions ──────────────────────────────────────
    function setColors(themeName, mode) {
        SocketService.sendCommand("theme", "set_colors", {
            theme_name: themeName,
            mode: mode ?? "dark"
        });
    }

    function toggleMode() {
        SocketService.sendCommand("theme", "toggle_mode", {});
    }

    // ── Settings — radius, fontName, widgetOpacity, or any
    // Hyprland-only key (windowGapsIn, blurEnabled, ...). scope
    // defaults to "shared" to match the daemon's own default. ──────
    function setSetting(key, value, scope) {
        root._queueSetting("set_setting", key, value, scope ?? "shared");
        root._sendNextSetting();
    }
    // For sliders: waits until the value has stopped changing.
    function setSettingDebounced(key, value, scope) {
        root._queueSetting("set_setting", key, value, scope ?? "shared");
        _settingDebounce.restart();
    }

    // How solid the panels are, for a slider. The blur
    // behind them is Hyprland's, and it is only turned on while there is
    // something to see through.
    function setOpacity(value) {
        setSettingDebounced("widgetOpacity", value, "shell");
        setSettingDebounced("blurShell", value < 1, "hyprland");
    }

    // Whether the windows change along with the shell: borders, gaps,
    // shadows and the way they move.
    readonly property bool windowsFollowStyle: ThemeState.shell.windowsFollowStyle ?? true

    function setWindowsFollowStyle(follow) {
        _queueSetting("set_setting", "windowsFollowStyle", follow, "shell");
        _queueWindowLook(follow, StyleSettings.style, StyleSettings.outlineColor);
        _sendNextSetting();
    }
    // ── Font ──────────────────────────────────────────────────────────
    // While fontFollowsStyle, the font is the style's own (Styles.qml), or
    // the default if that one isn't installed. Picking one ends that.
    readonly property string defaultFont: "Noto Nerd Font"
    readonly property bool fontFollowsStyle: ThemeState.shell.fontFollowsStyle ?? true
    // Read once: a font installed later shows after a restart of the shell.
    readonly property var installedFonts: Qt.fontFamilies()
    // What makes sense for text in the picker: not the Noto families for
    // one script or for symbols, nor the Nerd Fonts' "Propo" twins.
    readonly property var pickableFonts: {
        const keep = ["Noto Sans", "Noto Serif", "Noto Sans Mono", "Noto Sans Display", "Noto Serif Display"];
        const seen = new Set();
        return installedFonts.filter(f => {
            if (seen.has(f))
                return false;
            seen.add(f);
            if (/Propo$/.test(f) || /emoji|symbol|lucide|icons?$/i.test(f))
                return false;
            if (/^Noto /.test(f) && !/Nerd Font/.test(f))
                return keep.includes(f);
            return true;
        }).sort((a, b) => a.localeCompare(b));
    }

    function hasFont(family) {
        return installedFonts.includes(family);
    }
    function styleFont(name) {
        const font = Styles.get(name).font ?? "";
        return font !== "" && hasFont(font) ? font : defaultFont;
    }
    function setFontFollowsStyle(follow) {
        _queueSetting("set_setting", "fontFollowsStyle", follow, "shell");
        if (follow)
            _queueSetting("set_setting", "fontName", styleFont(currentStyle), "shared");
        _sendNextSetting();
    }
    function setFont(family) {
        _queueSetting("set_setting", "fontFollowsStyle", false, "shell");
        _queueSetting("set_setting", "fontName", family, "shared");
        _sendNextSetting();
    }

    // Following the style but showing another font: the first start after
    // this setting arrived, or a look that came with a font of its own.
    readonly property bool _fontBehind: fontFollowsStyle && ThemeState.shared.fontName !== undefined && _wantedStyle === "" && ThemeState.shared.fontName !== styleFont(StyleSettings.style)
    on_FontBehindChanged: if (_fontBehind) _fontCatchUp.restart()
    property Timer _fontCatchUp: Timer {
        // Long enough for a change on its way to land first.
        interval: 1500
        onTriggered: {
            if (root._fontBehind && !root._settingInFlight)
                root.setFontFollowsStyle(true);
            else if (root._fontBehind)
                restart();
        }
    }

    function setOutlineColor(name) {
        _queueSetting("set_setting", "outlineColor", name, "shell");
        _queueWindowLook(windowsFollowStyle, StyleSettings.style, name);
        _sendNextSetting();
    }
    function _queueWindowLook(follow, style, outlineColor) {
        _queueSetting("set_setting", "windowMotion", follow ? style : Styles.fallback, "hyprland");
        _queueSetting("set_setting", "windowBorderColor", follow ? outlineColor : "auto", "hyprland");
    }

    // The style in use, or the one on its way: the daemon takes a moment,
    // and by then the user may have moved on to another.
    readonly property string currentStyle: _wantedStyle !== "" ? _wantedStyle : StyleSettings.style
    property string _wantedStyle: ""

    property Timer _wantedStyleTimeout: Timer {
        interval: 5000
        onTriggered: root._wantedStyle = ""
    }
    property Connections _styleArrival: Connections {
        target: StyleSettings
        function onStyleChanged() {
            if (StyleSettings.style === root._wantedStyle)
                root._wantedStyle = "";
        }
    }

    // For keybinds: nothing is open to show the change, so the OSD does.
    // `what` is "style" or "bar".
    signal switched(string what, string name)

    function cycleStyle(step) {
        const names = Styles.names;
        const index = names.indexOf(currentStyle) + step;
        const name = names[(index + names.length) % names.length];
        setStyle(name);
        switched("style", Styles.get(name).label);
    }
    function setFloatingBar(floating) {
        setSetting("barStyle", floating ? "islands" : "full", "shell");
    }
    function toggleFloatingBar() {
        const floating = StyleSettings.barStyle !== "islands";
        setFloatingBar(floating);
        switched("bar", floating ? "Floating" : "Full width");
    }

    // Switches to one of Styles.presets. What the user can change goes to
    // what they had with it, or else to the style's own.
    function setStyle(name) {
        if (name === currentStyle)
            return;
        // Until the last switch arrives, this is still the one before it.
        const from = StyleSettings.style;
        _wantedStyle = name;
        _wantedStyleTimeout.restart();

        const shell = ThemeState.shell;
        const preset = Styles.get(name);
        const opacity = name === from ? StyleSettings.widgetOpacity : shell[name + "Opacity"] ?? preset.opacity;
        const radius = ThemeState.shared.radius ?? StyleSettings.radius;
        const queue = (key, value, scope) => _queueSetting("set_setting", key, value, scope);

        queue(from + "Radius", radius, "shell");
        queue(from + "Outline", StyleSettings.enableWidgetBorders, "shell");
        queue(from + "Opacity", StyleSettings.widgetOpacity, "shell");
        queue("style", name, "shell");
        queue("radius", name === from ? radius : shell[name + "Radius"] ?? preset.radius, "shared");
        queue("enableWidgetBorders", name === from ? StyleSettings.enableWidgetBorders : shell[name + "Outline"] ?? preset.outline, "shell");
        queue("widgetOpacity", opacity, "shell");
        queue("blurShell", opacity < 1, "hyprland");
        if (fontFollowsStyle)
            queue("fontName", styleFont(name), "shared");

        if (windowsFollowStyle) {
            _queueWindowLook(true, name, StyleSettings.outlineColor);
            for (const key in preset.windows) {
                const current = ThemeState.hyprland[key];
                if (current !== undefined)
                    queue(from + "_" + key, current, "shell");
                queue(key, (name === from ? current : shell[name + "_" + key]) ?? preset.windows[key], "hyprland");
            }
        }
        _sendNextSetting();
    }

    // Each command is sent after the previous answer. Settings that wait
    // together go as one: the daemon rewrites every config and Hyprland
    // reloads its own for each command, not for each setting.
    // Keyed by setting, so only the latest value of each is sent.
    property var _queuedSettings: ({})
    property bool _settingInFlight: false

    property Timer _settingDebounce: Timer {
        interval: 300
        onTriggered: root._sendNextSetting()
    }
    // If the daemon never answers, don't block later changes.
    property Timer _settingAnswerTimeout: Timer {
        interval: 5000
        onTriggered: root._settingAnswered()
    }

    function _queueSetting(action, key, value, scope) {
        const payload = {
            key: key,
            value: value
        };
        if (scope !== undefined)
            payload.scope = scope;
        root._queuedSettings[action + "/" + (scope ?? "") + "/" + key] = {
            action: action,
            payload: payload
        };
    }
    function _sendNextSetting() {
        const id = Object.keys(root._queuedSettings)[0];
        if (root._settingInFlight || id === undefined)
            return;
        let next = root._queuedSettings[id];
        delete root._queuedSettings[id];
        if (next.action === "set_setting") {
            const all = [next.payload];
            for (const other of Object.keys(root._queuedSettings)) {
                if (root._queuedSettings[other].action !== "set_setting")
                    continue;
                all.push(root._queuedSettings[other].payload);
                delete root._queuedSettings[other];
            }
            if (all.length > 1)
                next = {
                    action: "set_settings",
                    payload: {
                        settings: all
                    }
                };
        }
        root._settingInFlight = true;
        _settingAnswerTimeout.restart();
        SocketService.sendCommand("theme", next.action, next.payload);
    }
    function _settingAnswered() {
        _settingAnswerTimeout.stop();
        root._settingInFlight = false;
        // While a slider is still moving, its debounce sends the rest.
        if (!_settingDebounce.running)
            root._sendNextSetting();
    }

    // ── Chroma extraction settings — algorithm, saturation,
    // bg_saturation, contrast, resize_to. Separate from setSetting()
    // above: these live outside the shared/shell/hyprland style
    // scopes entirely (see the daemon's StateManager), so there's no
    // scope parameter here. If a wallpaper-derived theme is currently
    // active, the daemon live-reapplies colors from it immediately —
    // reflected in the chromaSettingUpdated signal's `reapplied` flag,
    // and (separately) in ThemeState reacting to the resulting
    // state.json change, same as any other theme update. ───────────
    function setChromaSetting(key, value) {
        root._queueSetting("set_chroma_setting", key, value);
        root._sendNextSetting();
    }
    function setChromaSettingDebounced(key, value) {
        root._queueSetting("set_chroma_setting", key, value);
        _settingDebounce.restart();
    }

    // ── Fetch methods (these two ARE only known by the daemon —
    // not part of state.json, so ThemeState can't give them) ────
    function fetchWallpapers() {
        SocketService.sendCommand("theme", "get_wallpapers", {});
    }

    function fetchThemes() {
        SocketService.sendCommand("theme", "get_themes", {});
    }
}