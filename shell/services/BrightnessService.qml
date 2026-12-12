pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string backlightPath: ""
    property real currentBrightness: 0
    property real maxBrightness: 100
    property bool isAvailable: backlightPath !== ""
    property real percentage: maxBrightness > 0 ? (currentBrightness / maxBrightness) : 0

    property Process _detect_device: Process {
        id: backlightProcess

        stdout: StdioCollector {
            onStreamFinished: {
                let devices = text.trim().split('\n');
                let devName = devices[0];

                if (devName !== "") {
                    root.backlightPath = "/sys/class/backlight/" + devName;
                    console.log("Found Backlight:", root.backlightPath);
                } else {
                    console.warn("No display brightness control found.");
                }
            }
        }

        Component.onCompleted: {
            exec(["ls", "/sys/class/backlight"]);
        }
    }

    property FileView _maxFile: FileView {
        path: root.backlightPath !== "" ? root.backlightPath + "/max_brightness" : ""

        onTextChanged: {
            let val = parseInt(text().trim());
            if (!isNaN(val))
                root.maxBrightness = val;
        }
    }

    property FileView _currentFile: FileView {
        path: root.backlightPath !== "" ? root.backlightPath + "/brightness" : ""
        watchChanges: true

        onFileChanged: reload()

        // onLoaded, not onTextChanged: after a failed write the text is
        // unchanged, but currentBrightness still has to be corrected.
        onLoaded: {
            // Still writing: this is an older value than the one shown.
            if (root._setProc.running)
                return;
            let val = parseInt(text().trim());
            if (!isNaN(val)) {
                root.currentBrightness = val;
            }
        }
    }

    // One brightnessctl at a time. While dragging, only the newest value
    // is kept, so they neither pile up nor finish out of order.
    property int _wanted: 0
    property int _sent: 0
    property Process _setProc: Process {
        onExited: {
            if (root._wanted !== root._sent)
                root._write();
            else
                root._currentFile.reload();
        }
    }
    function _write() {
        _sent = _wanted;
        _setProc.exec(["brightnessctl", "s", _sent.toString()]);
    }

    function setPercentage(val) {
        if (!isAvailable)
            return;

        val = Math.max(0.0, Math.min(1.0, val));

        let absTarget = Math.round(root.maxBrightness * val);

        let minBrightness = Math.round(root.maxBrightness * 0.05);
        if (absTarget < minBrightness) {
            absTarget = minBrightness;
        }

        // Shown right away instead of after the write, otherwise sliders
        // jump back to the old value for a moment.
        root.currentBrightness = absTarget;
        root._wanted = absTarget;
        if (!root._setProc.running)
            root._write();
    }
}
