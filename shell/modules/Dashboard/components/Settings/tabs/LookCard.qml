import QtQuick
import Quickshell.Widgets
import qs.core
import qs.services

// One of the user's saved themes (see Looks): its wallpaper with the bar
// where it would be, and its colors.
PreviewCard {
    id: root

    required property var look

    readonly property var _shell: look.settings.shell
    readonly property int _barEdge: (ScreenLayouts.presets[_shell.screenLayout] ?? ScreenLayouts.presets[ScreenLayouts.fallback]).bar
    readonly property bool _floating: _shell.barStyle === "islands"

    label: look.name
    hint: [Styles.get(_shell.style).label, (ScreenLayouts.presets[_shell.screenLayout] ?? ScreenLayouts.presets[ScreenLayouts.fallback]).label, _floating ? "Floating bar" : "", look.mode === "light" ? "Light" : "Dark"].filter(part => part !== "").join(" · ")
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

    ClippingRectangle {
        id: screen
        anchors.fill: parent
        radius: Math.min(Theme.radiusSmall, 6) * root.uiScale
        color: root.look.colors.background

        Image {
            anchors.fill: parent
            source: "file://" + encodeURI(root.look.wallpaper).replace(/#/g, "%23").replace(/\?/g, "%3F")
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // Decode near the shown size, not the wallpaper's full size.
            sourceSize.width: 300 * root.uiScale
            sourceSize.height: 170 * root.uiScale
        }

        // The bar: one piece, or three when it floats.
        Grid {
            readonly property bool vertical: root._barEdge === Qt.LeftEdge || root._barEdge === Qt.RightEdge
            readonly property real inset: root._floating ? 4 * root.uiScale : 0
            readonly property real length: (vertical ? screen.height : screen.width) - 2 * inset
            readonly property int pieces: root._floating ? 3 : 1
            readonly property real thickness: 9 * root.uiScale

            id: bar
            columns: vertical ? 1 : pieces
            spacing: 14 * root.uiScale
            x: root._barEdge === Qt.RightEdge ? screen.width - width - inset : inset
            y: root._barEdge === Qt.BottomEdge ? screen.height - height - inset : inset

            Repeater {
                model: bar.pieces

                Rectangle {
                    readonly property real along: (bar.length - (bar.pieces - 1) * bar.spacing) / bar.pieces
                    width: bar.vertical ? bar.thickness : along
                    height: bar.vertical ? along : bar.thickness
                    radius: root._floating ? bar.thickness / 2 : 0
                    color: root.look.colors.background
                }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: swatches.width + 14 * root.uiScale
            height: swatches.height + 12 * root.uiScale
            radius: Math.min(root.look.settings.shared.radius ?? 0, 24) * 0.4 * root.uiScale
            color: root.look.colors.background

            Row {
                id: swatches
                anchors.centerIn: parent
                spacing: 4 * root.uiScale

                Repeater {
                    model: ["accent", "color1", "color2", "color3", "color5", "color6"]

                    Rectangle {
                        required property string modelData
                        width: 11 * root.uiScale
                        height: width
                        radius: width / 2
                        color: root.look.colors[modelData]
                    }
                }
            }
        }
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
