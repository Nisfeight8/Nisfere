pragma Singleton
import QtQuick
import Quickshell

// Where the shell keeps its files, in one place. The cache folder is the
// same one install.sh makes and the daemon uses (see its config.py).
Singleton {
    readonly property string cache: Quickshell.env("HOME") + "/.cache/nisfere"

    function cacheFile(name) {
        return cache + "/" + name;
    }
}
