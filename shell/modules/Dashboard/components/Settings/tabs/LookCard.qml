import QtQuick
import qs.core
import qs.services

// One of the user's saved themes (see Looks).
LookPreview {
    id: root

    selected: Looks.busyAction === "apply_look" ? Looks.busyId === look.id : Looks.isCurrent(look)

    signal exportRequested

    // The buttons are inside the card, so their clicks arrive here too.
    onTapped: {
        if (!deleteButton.isHovered && !exportButton.isHovered && !selected)
            Looks.apply(look.id);
    }

    HoverHandler {
        id: cardHover
        // The whole card: what is in here belongs to the drawing.
        parent: root
    }

    Row {
        anchors {
            top: parent.top
            right: parent.right
            margins: 5 * root.uiScale
        }
        spacing: 4 * root.uiScale
        visible: cardHover.hovered || deleteButton.armed

        IconButton {
            id: exportButton
            enabled: !Looks.busy
            icon: "share"
            size: 26 * root.uiScale
            variant: IconButton.Filled
            idleOpacity: 1
            tooltipText: "Export to a file"
            onTapped: root.exportRequested()
        }

        // Asks for a second click instead of opening a dialog.
        IconButton {
            id: deleteButton

            property bool armed: false

            enabled: !Looks.busy
            icon: armed ? "check" : "trash-2"
            size: 26 * root.uiScale
            variant: IconButton.Filled
            accent: Theme.color1
            isActive: armed
            idleOpacity: 1
            tooltipText: armed ? "Click again to delete" : "Delete"
            onTapped: {
                if (armed)
                    Looks.remove(root.look.id);
                armed = !armed;
            }

            Timer {
                interval: 3000
                running: deleteButton.armed
                onTriggered: deleteButton.armed = false
            }
        }
    }
}
