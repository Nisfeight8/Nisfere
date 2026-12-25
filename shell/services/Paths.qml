pragma Singleton
import QtQuick
import Quickshell

// Where the shell keeps its files, in one place. The cache folder and the
// socket are where install.sh and the daemon have them (see its config.py).
Singleton {
    readonly property string cache: Quickshell.env("HOME") + "/.cache/nisfere"

    // The user's own runtime folder (/run/user/<uid>): private, and emptied
    // at logout.
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    // Where the daemon listens; its socket unit says the same (%t).
    readonly property string socket: runtime + "/nisfere-shell.sock"

    function cacheFile(name) {
        return cache + "/" + name;
    }
}
