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
        case "chroma_setting_updated":
            root._settingAnswered();
            root.chromaSettingUpdated(payload.success ?? false, payload.key ?? "", payload.value, payload.reapplied ?? false);
            break;
        case "error":
            if (payload.action === "set_setting" || payload.action === "set_chroma_setting")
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

    // How solid the panels are, for a slider. The blur behind them is Hyprland's, and it
    // is only turned on while there is something to see through.
    function setOpacity(value) {
        setSettingDebounced("widgetOpacity", value, "shell");
        setSettingDebounced("blurShell", value < 1, "hyprland");
    }

    // Switches to one of Styles.presets. Corners, outlines and opacity go
    // to the ones the user had with it, or else to its own.
    function setStyle(name) {
        const from = StyleSettings.style;
        if (name === from)
            return;
        const shell = ThemeState.shell;
        const preset = Styles.get(name);
        setSetting("style", name, "shell");
        setSetting("radius", shell[name + "Radius"] ?? preset.radius, "shared");
        setSetting("enableWidgetBorders", shell[name + "Outline"] ?? preset.outline, "shell");
        const opacity = shell[name + "Opacity"] ?? preset.opacity;
        setSetting("widgetOpacity", opacity, "shell");
        setSetting("blurShell", opacity < 1, "hyprland");
        setSetting(from + "Radius", ThemeState.shared.radius ?? StyleSettings.radius, "shell");
        setSetting(from + "Outline", StyleSettings.enableWidgetBorders, "shell");
        setSetting(from + "Opacity", StyleSettings.widgetOpacity, "shell");
    }

    // Settings are sent one at a time, each after the previous answer.
    // The daemon runs commands concurrently and every one of them rewrites
    // the whole state file, so two at once could undo each other.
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
        const next = root._queuedSettings[id];
        delete root._queuedSettings[id];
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