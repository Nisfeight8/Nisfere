pragma Singleton
import QtQuick
import QtQuick.Dialogs
import QtCore
import Quickshell

import qs.services

// The themes the user has saved: wallpaper, colors, style, bar and window
// look together. "Themes" in the UI, "looks" in the code, where a theme is
// a color scheme (see ThemeActions). The daemon keeps them.
Singleton {
    id: root

    property var list: []
    // The look that undo() goes back from, empty if there is nothing to undo.
    property string undoName: ""
    // Why the last action failed, empty if it didn't.
    property string error: ""
    // The action that is still running, and the look it is for.
    property string busyAction: ""
    property string busyId: ""
    readonly property bool busy: busyAction !== ""

    signal saved(string name)
    signal applied(string name)
    signal imported(string name)
    signal exported(string path)

    function fetch() {
        SocketService.sendCommand("theme", "get_looks", {});
    }
    function save(name, replace) {
        _send("save_look", "", {
            name: name,
            replace: replace
        });
    }
    function apply(id) {
        _send("apply_look", id, {
            look_id: id
        });
    }
    function remove(id) {
        _send("delete_look", id, {
            look_id: id
        });
    }
    // From LookCatalog.list.
    function install(catalogId) {
        _send("install_look", catalogId, {
            catalog_id: catalogId
        });
    }
    function undo() {
        _send("undo_look", "", {});
    }

    // ── .nisfere files ───────────────────────────────────────────
    // `window` is the one that asks. A dialog without a window never opens.
    function chooseImport(window) {
        _openDialog(_importDialog, {
            parentWindow: window
        });
    }
    function chooseExport(look, window) {
        _openDialog(_exportDialog, {
            parentWindow: window,
            look: look
        });
    }
    // The dashboard is above every window, so it would cover the dialog.
    // It comes back when the dialog closes, which is why the dialog can't
    // be part of it.
    function _openDialog(component, properties) {
        if (busy || _dialog)
            return;
        ShellState.closeDashboard();
        _dialog = component.createObject(root, properties);
        _dialog.open();
    }
    function _dialogClosed() {
        ShellState.settingsTab = "looks";
        ShellState.openSettings(ShellState.activeScreenName);
        const dialog = _dialog;
        _dialog = null;
        Qt.callLater(() => dialog.destroy());
    }
    function _pathOf(url) {
        return decodeURIComponent(url.toString().replace(/^file:\/\//, ""));
    }

    property var _dialog: null
    readonly property Component _importDialog: Component {
        FileDialog {
            title: "Add a theme"
            currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
            nameFilters: ["Nisfere themes (*.nisfere)"]
            fileMode: FileDialog.OpenFile
            onAccepted: {
                root._send("import_look", "", {
                    path: root._pathOf(selectedFile)
                });
                root._dialogClosed();
            }
            onRejected: root._dialogClosed()
        }
    }
    readonly property Component _exportDialog: Component {
        FileDialog {
            required property var look
            readonly property url _folder: StandardPaths.writableLocation(StandardPaths.HomeLocation)

            title: "Export " + look.name
            currentFolder: _folder
            // The id is the name without what a file name can't have.
            selectedFile: _folder + "/" + encodeURIComponent(look.id) + ".nisfere"
            nameFilters: ["Nisfere themes (*.nisfere)"]
            defaultSuffix: "nisfere"
            fileMode: FileDialog.SaveFile
            onAccepted: {
                root._send("export_look", look.id, {
                    look_id: look.id,
                    path: root._pathOf(selectedFile)
                });
                root._dialogClosed();
            }
            onRejected: root._dialogClosed()
        }
    }

    function findByName(name) {
        const wanted = name.trim().toLowerCase();
        return list.find(look => look.name.toLowerCase() === wanted) ?? null;
    }

    // Whether everything in this look is what is in use right now.
    function isCurrent(look) {
        // A video's still is made for each screen: the video itself is what counts.
        if ((look.video || look.wallpaper) !== (ThemeState.video || ThemeState.wallpaper) || look.mode !== ThemeState.mode || look.source_type !== ThemeState.sourceType)
            return false;
        return _matches(look.colors, ThemeState.shared) && _matches(look.settings.shared, ThemeState.shared) && _matches(look.settings.shell, ThemeState.shell) && _matches(look.settings.hyprland, ThemeState.hyprland);
    }
    // The same for the UI: one that is being applied counts already.
    function isSelected(look) {
        return busyAction === "apply_look" ? busyId === look.id : isCurrent(look);
    }
    function _matches(wanted, current) {
        return Object.keys(wanted).every(key => wanted[key] === current[key]);
    }

    function _send(action, id, payload) {
        if (busy)
            return;
        error = "";
        busyAction = action;
        busyId = id;
        // A download can take its time.
        _timeout.interval = action === "install_look" ? 180000 : 10000;
        _timeout.restart();
        SocketService.sendCommand("theme", action, payload);
    }
    function _finish(message) {
        _timeout.stop();
        busyAction = "";
        busyId = "";
        error = message;
    }

    property Timer _timeout: Timer {
        onTriggered: root._finish("The daemon did not answer")
    }

    property Connections _conn: Connections {
        target: SocketService

        function onMessageReceived(type, payload) {
            if (type === "looks") {
                root.list = payload.looks ?? [];
                root.undoName = payload.undo ?? "";
                if (payload.action !== root.busyAction)
                    return;
                root._finish("");
                if (payload.action === "save_look")
                    root.saved(payload.name);
                else if (payload.action === "apply_look")
                    root.applied(payload.name);
                else if (payload.action === "import_look" || payload.action === "install_look")
                    root.imported(payload.name);
                else if (payload.action === "export_look")
                    root.exported(payload.name);
            } else if (type === "error" && root.busy && payload.action === root.busyAction) {
                root._finish(payload.error ?? "Something went wrong");
            }
        }
    }
}
