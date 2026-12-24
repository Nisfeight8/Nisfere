pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Keeps the session locked when it should be, without hypridle:
//
// - Before the computer sleeps. The shell holds a "delay" sleep inhibitor
//   from logind, so the system waits until the lock is really on screen
//   (ShellState.lockSecure) before it sleeps, and on waking nothing of the
//   desktop shows. logind waits for that at most InhibitDelayMaxSec (5s).
// - When something calls `loginctl lock-session`.
// - When the shell comes back after a crash while locked. Quickshell starts
//   itself again after a crash, but unlocked, and Hyprland is left showing
//   its "lock screen app died" screen. A marker file in the runtime dir
//   says it was locked, so it locks again at once (Hyprland lets a new
//   client take over the lock: allow_session_lock_restore in misc.lua).
//   The runtime dir is emptied at logout, so the marker never outlives the
//   session.
//
// The helpers run under `setpriv --pdeathsig`, so they end with the shell
// even when it crashes, instead of piling up.
//
// Shell setting idleLockBeforeSleep (on unless set off).
Singleton {
    id: root

    readonly property bool lockBeforeSleep: ThemeState.shell.idleLockBeforeSleep ?? true

    // ── Crash recovery ───────────────────────────────────────────────
    readonly property string _marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nisfere-locked"

    property Process _markerCheck: Process {
        running: true
        command: ["test", "-e", root._marker]
        onExited: code => {
            if (code === 0)
                ShellState.isLocked = true;
        }
    }
    property Connections _lockedConnections: Connections {
        target: ShellState
        function onIsLockedChanged() {
            if (ShellState.isLocked)
                Quickshell.execDetached(["touch", root._marker]);
            else
                Quickshell.execDetached(["rm", "-f", root._marker]);
        }
        function onLockSecureChanged() {
            if (ShellState.lockSecure && root._sleeping && !root._released)
                root._letSleep();
        }
    }

    // ── Sleep ────────────────────────────────────────────────────────
    property bool _sleeping: false
    // Let go of the inhibitor for this sleep; taken again on waking.
    property bool _released: false

    // `cat` reads the shell's end of a pipe, so it ends, and the inhibitor
    // with it, as soon as the shell stops it or the shell dies.
    property Process _inhibitor: Process {
        running: root.lockBeforeSleep && !root._released
        stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "--", "systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Nisfere", "--why=Lock the screen before sleeping", "cat"]
    }

    // In case the lock never says it is up: sleep anyway, logind would
    // not wait much longer.
    property Timer _fallback: Timer {
        interval: 3000
        onTriggered: root._letSleep()
    }

    function _letSleep() {
        _fallback.stop();
        _released = true;
    }

    function _prepareForSleep(going) {
        if (going) {
            _sleeping = true;
            if (!lockBeforeSleep)
                return;
            ShellState.isLocked = true;
            if (ShellState.lockSecure)
                _letSleep();
            else
                _fallback.restart();
        } else {
            _sleeping = false;
            _released = false;
            _fallback.stop();
            IdleService.screensOn();
        }
    }

    // ── logind's signals ─────────────────────────────────────────────
    // This session's object path: logind escapes the id the way sd-bus
    // does, every byte outside [A-Za-z0-9], and a leading digit, as _xx.
    readonly property string _sessionId: Quickshell.env("XDG_SESSION_ID") || ""
    readonly property string _sessionPath: {
        if (_sessionId === "")
            return "";
        let out = "";
        for (let i = 0; i < _sessionId.length; i++) {
            const c = _sessionId[i];
            const alnum = /[A-Za-z0-9]/.test(c) && !(i === 0 && /[0-9]/.test(c));
            out += alnum ? c : "_" + c.charCodeAt(0).toString(16).padStart(2, "0");
        }
        return "/org/freedesktop/login1/session/" + out;
    }

    property Process _monitor: Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "--", "gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        stdout: SplitParser {
            onRead: line => root._onSignal(line)
        }
        // Starts again if the bus or gdbus goes away.
        onExited: root._monitorRestart.restart()
    }
    property Timer _monitorRestart: Timer {
        interval: 2000
        onTriggered: root._monitor.running = true
    }

    function _onSignal(line) {
        // "/org/freedesktop/login1: org.freedesktop.login1.Manager.PrepareForSleep (true,)"
        // "/org/freedesktop/login1/session/_32: org.freedesktop.login1.Session.Lock ()"
        const m = line.match(/^(\S+): org\.freedesktop\.login1\.(Manager\.PrepareForSleep|Session\.Lock) \((.*)\)/);
        if (!m)
            return;
        if (m[2] === "Manager.PrepareForSleep")
            _prepareForSleep(m[3].startsWith("true"));
        else if (_sessionPath === "" || m[1] === _sessionPath)
            ShellState.isLocked = true;
    }
}
