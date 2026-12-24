pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower

// What happens when nobody touches the computer: lock it, turn the screens
// off, then suspend. Each one counts from the last input on its own, so
// with the defaults the screens go off five minutes after the lock and
// the computer sleeps five minutes after that. Apps that ask to stay awake
// (a video playing, a game) hold all three back.
//
// Shell settings, in minutes, 0 for never: idleLockMinutes,
// idleScreenOffMinutes, idleSuspendMinutes. idleKeepAwakeForMedia holds
// them back while music or a video plays, since browsers don't always ask
// for it themselves. idleSuspendOnAC lets it sleep while plugged in too.
Singleton {
    id: root

    readonly property var lockChoices: [0, 1, 2, 3, 5, 10, 15, 30]
    readonly property var screenOffChoices: [0, 1, 2, 3, 5, 10, 15, 30, 60]
    readonly property var suspendChoices: [0, 5, 10, 15, 20, 30, 60, 120]

    readonly property real lockMinutes: ThemeState.shell.idleLockMinutes ?? 5
    readonly property real screenOffMinutes: ThemeState.shell.idleScreenOffMinutes ?? 10
    readonly property real suspendMinutes: ThemeState.shell.idleSuspendMinutes ?? 15
    readonly property bool keepAwakeForMedia: ThemeState.shell.idleKeepAwakeForMedia ?? true
    readonly property bool suspendOnAC: ThemeState.shell.idleSuspendOnAC ?? true

    // Keep awake ("caffeine"): holds all three back until turned off, from
    // the control center, the bar or `qs ipc call idle toggleKeepAwake`.
    // Not saved: a restart turns it off, so it is never forgotten on.
    property bool keepAwake: false
    function toggleKeepAwake() {
        keepAwake = !keepAwake;
    }

    readonly property bool _mediaHold: keepAwake || (keepAwakeForMedia && MediaService.isPlaying)

    function screensOn() {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"on\" })"]);
    }
    function screensOff() {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"off\" })"]);
    }

    // A monitor keeps the timeout it was made with, so each one is made
    // again whenever its time changes, and not made at all while it is off.
    property Instantiator _lockMonitor: Instantiator {
        model: root.lockMinutes > 0 && !root._mediaHold ? [root.lockMinutes] : []
        delegate: IdleMonitor {
            required property real modelData
            timeout: modelData * 60
            respectInhibitors: true
            onIsIdleChanged: {
                if (isIdle)
                    ShellState.isLocked = true;
            }
        }
    }

    property Instantiator _screenMonitor: Instantiator {
        model: root.screenOffMinutes > 0 && !root._mediaHold ? [root.screenOffMinutes] : []
        delegate: IdleMonitor {
            required property real modelData
            timeout: modelData * 60
            respectInhibitors: true
            property bool _turnedOff: false
            onIsIdleChanged: {
                if (isIdle) {
                    _turnedOff = true;
                    root.screensOff();
                } else if (_turnedOff) {
                    _turnedOff = false;
                    root.screensOn();
                }
            }
            // Gone while the screens were off (media started, the time
            // changed): they come back on.
            Component.onDestruction: {
                if (_turnedOff)
                    root.screensOn();
            }
        }
    }

    property Instantiator _suspendMonitor: Instantiator {
        model: root.suspendMinutes > 0 && !root._mediaHold && (root.suspendOnAC || UPower.onBattery) ? [root.suspendMinutes] : []
        delegate: IdleMonitor {
            required property real modelData
            timeout: modelData * 60
            respectInhibitors: true
            // The lock before it comes from LockGuard, which hears the
            // system going to sleep.
            onIsIdleChanged: {
                if (isIdle)
                    PowerService.suspend();
            }
        }
    }
}
