pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    property bool isActive: false

    property FileView _stateFile: FileView {
        blockLoading: true
        path: Paths.cacheFile("nightlight_state")
        onLoaded: root.isActive = (text().trim() === "1")
    }

    // Owned by the shell, so the saved state also starts it after a reboot.
    // It's a manual on/off switch, so both temperatures are the warm one
    // (wlsunset needs them to differ) and the time of day doesn't matter.
    // The fixed times only avoid needing a location.
    property Process _proc: Process {
        running: root.isActive && !Compositor.nested
        // Clears a leftover instance first: only one can control gamma.
        command: ["sh", "-c", "pkill -x wlsunset && sleep 0.3; exec wlsunset -t 4000 -T 4001 -S 06:30 -s 18:30"]
        // Died on its own: don't keep showing it as active.
        onExited: root.isActive = false
    }

    function toggle() {
        root.isActive = !root.isActive;
        _stateFile.setText(root.isActive ? "1" : "0");
    }
}
