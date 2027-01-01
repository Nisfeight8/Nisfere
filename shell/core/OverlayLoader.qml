import QtQuick
import Quickshell

// Holds an OverlayWindow: made when it opens, and gone when it has finished
// closing.
Scope {
    id: root

    property bool opened: false
    default property Component content

    onOpenedChanged: {
        if (opened)
            loader.activeAsync = true;
    }

    LazyLoader {
        id: loader
        component: root.content
    }
    Connections {
        target: loader.item
        function onShowingChanged() {
            if (!loader.item.showing && !root.opened)
                loader.active = false;
        }
    }
}
