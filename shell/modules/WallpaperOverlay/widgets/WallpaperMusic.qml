import QtQuick
import qs.services

// The music effects over the wallpaper: the visualizer, as wide as the
// room it is given (so never under a bar on the left or the right). It
// grows from the edge it is nearest to: `direction` comes from where it
// was put (see WallpaperOverlay). While the desktop is being arranged and
// nothing plays, a faint sample stands in, so it can still be moved and
// shows how it will look.
//
// The lyrics are a widget of their own (see WallpaperLyrics).
Item {
    id: root

    property bool editing: false
    // "up", "down" or "center".
    property string direction: "center"

    implicitHeight: 200

    // Only made while there is something to show: no drawing, and no
    // bindings on the sound, the rest of the time.
    Loader {
        anchors.fill: parent
        active: MediaService.isPlaying || root.editing
        sourceComponent: Component {
            WallpaperVisualizer {
                direction: root.direction
                sample: !MediaService.isPlaying
            }
        }
    }
}
