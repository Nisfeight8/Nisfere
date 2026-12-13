import QtQuick
import qs.services

// A setting that shows its new value right away. The daemon takes a moment
// to save it, and by then the user may have changed it again.
QtObject {
    id: root

    required property string key
    required property string scope
    // The value that is really in use.
    required property string saved

    readonly property string value: _wanted !== "" ? _wanted : saved
    property string _wanted: ""

    function set(next) {
        if (next === value)
            return;
        _wanted = next;
        _timeout.restart();
        ThemeActions.setSetting(key, next, scope);
    }

    onSavedChanged: {
        if (saved === _wanted)
            _wanted = "";
    }
    // It was never saved: back to what it was.
    readonly property Timer _timeout: Timer {
        interval: 5000
        onTriggered: root._wanted = ""
    }
}
