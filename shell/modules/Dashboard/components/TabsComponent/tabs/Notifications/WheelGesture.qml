import QtQuick

// Wheel events have no begin or end, so a touchpad swipe is a run of them
// without a pause. The first item to claim it owns it until it ends.
Timer {
    id: root

    property Item owner: null

    signal finished(Item owner)

    function claim(item) {
        if (!running)
            owner = item;
        restart();
        return owner === item;
    }

    interval: 150
    onTriggered: {
        const last = owner;
        owner = null;
        if (last)
            finished(last);
    }
}
