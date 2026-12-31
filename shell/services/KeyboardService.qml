pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: keyboardService

    property var availableLayouts: []
    property string currentLayout: ""
    readonly property var layoutMap: {
        "us": {
            "short": "US",
            "full": "English (US)"
        },
        "en": {
            "short": "US",
            "full": "English (US)"
        },
        "gr": {
            "short": "GR",
            "full": "Ελληνικά (GR)"
        },
        "fr": {
            "short": "FR",
            "full": "Français (FR)"
        },
        "de": {
            "short": "DE",
            "full": "Deutsch (DE)"
        }
    }

    function changeLayout(index) {
        Compositor.switchKeyboardLayout(index);
    }
    function toggleLayout() {
        Compositor.switchKeyboardLayout("next");
    }
    function getFull(code) {
        return layoutMap[code]?.full || code.toUpperCase();
    }
    function getShort(code) {
        return layoutMap[code]?.short || code.toUpperCase();
    }
    // "English (US)" → "en"
    function _codeOf(name) {
        return name.substring(0, 2).toLowerCase();
    }

    Connections {
        target: Compositor
        function onKeyboardLayoutChanged(name) {
            keyboardService.currentLayout = keyboardService._codeOf(name);
        }
        // It can have other layouts now.
        function onConfigReloaded() {
            keyboardService._read();
        }
    }
    Component.onCompleted: _read()
    function _read() {
        Compositor.readDevices(devices => {
            const kb = devices?.keyboards?.find(k => k.main);
            if (!kb)
                return;
            currentLayout = _codeOf(kb.active_keymap);
            availableLayouts = kb.layout ? kb.layout.split(",") : [];
        });
    }
}
