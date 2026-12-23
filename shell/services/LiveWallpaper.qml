pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// A video wallpaper (played by mpvpaper, see the daemon's live_wallpaper.py)
// is paused whenever nobody can see it: windows over it on every screen,
// the session locked, or on battery if the user asked for that. Paused,
// mpv decodes nothing, so it costs next to nothing.
//
// mpv is told through its own socket; it comes and goes with the video, so
// this keeps trying to reach it while there is one.
Singleton {
    id: root

    readonly property bool active: ThemeState.video !== "" && (ThemeState.shell.liveWallpapers ?? true)
    readonly property bool pauseOnBattery: ThemeState.shell.livePauseOnBattery ?? false
    // One video plays on every screen: it runs while any of them shows it.
    readonly property bool shouldPlay: !ShellState.isLocked && HyprlandData.anyScreenShowingWallpaper && !(pauseOnBattery && UPower.onBattery)

    onShouldPlayChanged: _tell()
    onActiveChanged: {
        if (!active)
            _mpv.connected = false;
    }

    function _tell() {
        if (!_mpv.connected)
            return;
        _mpv.write(JSON.stringify({
            command: ["set_property", "pause", !shouldPlay]
        }) + "\n");
        _mpv.flush();
    }

    property Socket _mpv: Socket {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nisfere-mpv.sock"
        // mpv answers every command: not needed here.
        parser: SplitParser {}
        onConnectedChanged: {
            if (connected)
                root._tell();
        }
    }

    // While the video is being made to fit the screen, or mpv starts again
    // for another one, there is nothing to reach yet.
    property Timer _retry: Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.active && !root._mpv.connected
        onTriggered: root._mpv.connected = true
    }
}
