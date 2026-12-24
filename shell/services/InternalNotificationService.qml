pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    // Guards — prevent firing on initial property load at startup
    property bool _ready: false

    Component.onCompleted: Qt.callLater(() => {
        root._ready = true;
    })

    // ── notify-send ───────────────────────────────────────────────
    function send(title, body, icon, urgency) {
        // Detached: a shared Process dropped messages sent close together.
        Quickshell.execDetached(["notify-send", "--app-name", "Nisfere", "--icon", icon ?? "preferences-desktop", "--urgency", urgency ?? "normal", "--expire-time", "4000", title, body ?? ""]);
    }

    // notify-send stays alive until the notification is answered or closed,
    // so each one with actions needs its own process.
    property Component _actionProcComp: Component {
        Process {
            id: actionProc
            property var commands: ({})
            stdout: StdioCollector {
                onStreamFinished: {
                    const cmd = actionProc.commands[text.trim()];
                    if (typeof cmd === "function")
                        cmd();
                    else if (cmd)
                        Quickshell.execDetached(cmd);
                }
            }
            onExited: Qt.callLater(() => actionProc.destroy())
        }
    }

    // actions: [{ id: "open", label: "Open Video", command: [...] }, ...];
    // `run: () => ...` instead of a command does something in the shell.
    function sendWithActions(title, body, icon, urgency, actions) {
        let args = ["--app-name", "Nisfere", "--icon", icon ?? "preferences-desktop", "--urgency", urgency ?? "normal", "--expire-time", "10000"];
        let map = {};
        for (const a of actions) {
            args.push("--action", `${a.id}=${a.label}`);   // ← comma -> equals
            map[a.id] = a.run ?? a.command;
        }
        args.push(title, body ?? "");

        const proc = root._actionProcComp.createObject(root, {
            commands: map,
            command: ["notify-send"].concat(args)
        });
        proc.running = true;
    }
    // ── Theme & Wallpaper ─────────────────────────────────────────
    property Connections themeCon: Connections {
        target: ThemeActions

        function onWallpaperSet(success, path) {
            if (!success)
                return;
            let name = path.split("/").pop().replace(/\.[^.]+$/, "");
            // The picture itself as the icon; a frame of it, for a video.
            const entry = ThemeActions.wallpapers.find(w => w.path === path);
            root.send("Wallpaper", name, entry?.thumb || path);
        }

        function onThemeSet(success, name) {
            if (!success)
                return;
            root.send("Colors", name + "  ·  " + Colors.mode, "preferences-desktop-theme");
        }
    }

    property Connections looksCon: Connections {
        target: Looks

        function onApplied(name) {
            root.send("Theme", name, "preferences-desktop-theme");
        }
        function onImported(name) {
            root.send("Theme added", name, "preferences-desktop-theme");
        }
        function onExported(path) {
            root.send("Theme exported", path.replace(Quickshell.env("HOME"), "~"), "preferences-desktop-theme");
        }
    }

    // ── Network — watch property changes (no custom signals) ──────
    property Connections netCon: Connections {
        target: NetworkService

        function onWifiConnected(ssid) {
            root.send("Wi-Fi", ssid, "network-wireless");
        }
        function onWifiDisconnected() {
            root.send("Wi-Fi", "Disconnected", "network-wireless-offline", "low");
        }
        function onEthernetConnected(details) {
            root.send("Ethernet", details, "network-wired");
        }
        function onEthernetDisconnected() {
            root.send("Ethernet", "Disconnected", "network-wired-offline", "low");
        }
    }

    // ── Bluetooth — watch connectedDevicesCount ───────────────────
    property Connections bluetoothCon: Connections {
        target: BluetoothService

        property int _prevCount: 0
        property bool _prevEnabled: false

        function onConnectedDevicesCountChanged() {
            if (!root._ready)
                return;
            let curr = BluetoothService.connectedDevicesCount;
            if (curr > _prevCount)
                root.send("Bluetooth", BluetoothService.connectedDeviceName + " connected", "bluetooth-active");
            else if (curr < _prevCount && _prevCount > 0)
                root.send("Bluetooth", "Device disconnected", "bluetooth-disabled", "low");
            _prevCount = curr;
        }

        function onIsEnabledChanged() {
            if (!root._ready)
                return;
            if (BluetoothService.isEnabled)
                root.send("Bluetooth", "Enabled", "bluetooth-active", "low");
            else
                root.send("Bluetooth", "Disabled", "bluetooth-disabled", "low");
        }
    }
}
