pragma Singleton
import QtQuick
import Quickshell

import qs.services

// The ready-made themes that can be installed. The daemon downloads the
// list, only when fetch() is called. To install one, see Looks.install().
Singleton {
    id: root

    property var list: []
    property bool loading: false
    // Why the list could not be downloaded, empty if it could.
    property string error: ""

    // The daemon keeps the list for a while, `refresh` downloads it again.
    function fetch(refresh = false) {
        if (loading)
            return;
        loading = true;
        error = "";
        _timeout.restart();
        SocketService.sendCommand("theme", "get_look_catalog", {
            refresh: refresh
        });
    }
    function _finish(message) {
        _timeout.stop();
        loading = false;
        error = message;
    }

    property Timer _timeout: Timer {
        interval: 60000
        onTriggered: root._finish("It takes too long, try again later")
    }

    property Connections _conn: Connections {
        target: SocketService

        function onMessageReceived(type, payload) {
            if (type === "look_catalog") {
                root.list = payload.looks ?? [];
                root._finish("");
            } else if (type === "error" && payload.action === "get_look_catalog") {
                root._finish(payload.error ?? "Something went wrong");
            }
        }
    }
}
