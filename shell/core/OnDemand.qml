import QtQuick

// Holds a popup or a dialog that is made the first time it is asked
// for, not with the page: a page's menus and dialogs, most of them never
// opened, can be a good part of what opening it makes. Once made it is
// kept.
//
//     OnDemand {
//         id: menu
//         sourceComponent: PopupBox { ... }
//     }
//     menu.make().open(button)   // makes it if it isn't, then opens it
//     menu.isOpen                // false while it isn't made
//     menu.item?.close()
Loader {
    readonly property bool isOpen: item?.isOpen ?? false

    function make() {
        active = true;
        return item;
    }

    anchors.fill: parent
    active: false
    // Over the page, as the box itself would be.
    z: item ? item.z : 0
}
