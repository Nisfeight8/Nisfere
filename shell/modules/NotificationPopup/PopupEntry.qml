import QtQuick

// What one popup card stands for: the notifications of one app that came
// in while it was showing, or a single critical one.
QtObject {
    id: root

    required property string key
    property var items: [] // newest first
    readonly property var notif: items[0]
    readonly property bool isCritical: notif.isCritical ?? false

    // Set by NotificationPopup: whether it has a place on screen, and
    // whether it is done and only still there to fade out.
    property bool open: false
    property bool leaving: false

    // Pauses the countdown.
    property bool hold: false

    readonly property alias progress: countdown.progress
    signal expired

    function restart() {
        countdown.stop();
        countdown.progress = 1;
        // Critical ones stay until dismissed.
        if (!isCritical)
            countdown.start();
    }
    function stop() {
        countdown.stop();
    }

    readonly property NumberAnimation _countdown: NumberAnimation {
        id: countdown
        property real progress: 1
        target: countdown
        property: "progress"
        from: 1
        to: 0
        duration: 5000
        paused: running && root.hold
        onFinished: root.expired()
    }
}
