import QtQuick
import qs.core
import qs.services

// A ready-made theme (see LookCatalog). The first click installs it, after
// that it works like the user's own.
LookPreview {
    id: root

    readonly property var _installed: Looks.list.find(own => own.catalog_id === look.id) ?? null
    readonly property bool _installing: Looks.busyAction === "install_look" && Looks.busyId === look.id

    hint: "by " + look.author
    selected: _installed !== null && (Looks.busyAction === "apply_look" ? Looks.busyId === _installed.id : Looks.isCurrent(_installed))

    onTapped: {
        if (!_installed)
            Looks.install(look.id);
        else if (!selected)
            Looks.apply(_installed.id);
    }

    // Only shows the state, the click is the card's.
    IconButton {
        anchors {
            top: parent.top
            right: parent.right
            margins: 5 * root.uiScale
        }
        icon: root._installed ? "check" : "download"
        spinning: root._installing
        size: 26 * root.uiScale
        variant: IconButton.Filled
        idleOpacity: 1
        tooltipText: root._installing ? "Installing..." : root._installed ? "Installed, click to use it" : "Install (" + (root.look.size / 1048576).toFixed(1) + " MB)"
    }
}
