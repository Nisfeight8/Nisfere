import QtQuick
import qs.core
import qs.services

// The music effects over the wallpaper: the visualizer, with the lyrics
// hanging below it. As wide as the room it is given (so never under a
// bar on the left or the right), and always as tall, so it does not
// jump when a song has no lyrics. While the desktop is being arranged
// and nothing plays, a faint sample stands in, so it can still be moved.
Item {
    id: root

    property bool editing: false

    readonly property int gap: 120
    readonly property int visualizerHeight: 200
    // Three lines of lyrics, the middle one large.
    readonly property int lyricsHeight: 120

    implicitHeight: visualizerHeight + gap + lyricsHeight

    Item {
        anchors.fill: parent
        visible: MediaService.isPlaying
        opacity: MediaService.isPlaying ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutCubic
            }
        }

        // Only created while music is actually playing — same reason
        // AudioVisualizer.isActive gates cava itself: no point paying
        // for a component (or the process behind it) nobody can see.
        Loader {
            id: visualizerLoader
            anchors.top: parent.top
            width: parent.width
            height: root.visualizerHeight
            active: MediaService.isPlaying
            sourceComponent: Component {
                WallpaperVisualizer {}
            }
        }

        // Only created when LyricsService has a match for the track.
        Loader {
            id: lyricsLoader
            anchors {
                top: visualizerLoader.bottom
                topMargin: root.gap
                left: parent.left
                right: parent.right
            }
            height: item ? item.implicitHeight : 0
            active: LyricsService.hasLyrics
            sourceComponent: Component {
                WallpaperLyrics {}
            }
        }
    }

    // ── Stand-in while arranging with nothing playing ─────────────
    Item {
        anchors.fill: parent
        visible: root.editing && !MediaService.isPlaying

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.visualizerHeight - height) / 2
            spacing: 6
            Repeater {
                model: 24
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 20 + 90 * Math.abs(Math.sin(index * 0.7))
                    radius: 4
                    color: Theme.foreground
                    opacity: 0.35
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.visualizerHeight + root.gap + (root.lyricsHeight - height) / 2
            text: "Music effects"
            color: Theme.foreground
            opacity: 0.7
            font.family: Theme.fontName
            font.pixelSize: 24
            font.bold: true
        }
    }

    // Called by DesktopSlot when the music effects are moved: the lyrics
    // look at the wallpaper behind them again.
    function _measureLater() {
        lyricsLoader.item?._measureLater();
    }
}
