import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// The lyrics of the song over the wallpaper, karaoke style: the line
// before, the line now in large, the line after. A desktop widget of its
// own (see DesktopWidgets), always as tall as three lines, so it does not
// jump when lines wrap or a song has none.
//
// Readability, as with the clock: the lines take the theme's light or dark
// color, whichever stands out more on the wallpaper right behind them (see
// WallpaperTone), with a soft halo in the other tone for busy pictures. They
// show once that is known, so they never flash the wrong color first.
//
// The look follows the shell's style: a glow in Neon, a prompt in Terminal,
// tilted capitals in Manga, hollow letters in Outline, slanted in Paper.
Item {
    id: root

    // While arranging with no lyrics: sample lines, so it can be moved.
    property bool sample: false

    readonly property string _style: StyleSettings.style
    readonly property color _ink: tone.ink
    readonly property bool _neon: _style === "neon"
    readonly property bool _terminal: _style === "terminal"
    readonly property bool _manga: _style === "manga"
    readonly property bool _outline: _style === "outline"

    // The style's font comes with the theme's (see Styles.qml).
    readonly property string _font: Theme.fontName
    readonly property bool _italic: _manga || _style === "paper"
    readonly property int _weight: _style === "minimal" ? Font.Light : Font.Bold
    readonly property int _activeSize: _manga ? 28 : 26
    readonly property int _otherSize: 18
    // The lines before and after: thick enough to read over a picture.
    readonly property int _otherWeight: _style === "minimal" ? Font.Normal : Font.DemiBold
    // The lines before and after: a little behind the one now.
    readonly property color _otherColor: _style === "aurora" ? tone.readable(Theme.accent2, 3) : _ink
    readonly property real _otherOpacity: 0.85

    implicitHeight: 150

    // Shown once its colors are known; after a second anyway, should the
    // wallpaper never be read.
    property bool _waitedEnough: false
    readonly property bool _ready: tone.measured || _waitedEnough
    opacity: _ready && (sample || LyricsService.hasLyrics) ? (sample ? 0.7 : 1) : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    readonly property string _prevLine: {
        if (sample)
            return "The line before";
        const i = LyricsService.currentLineIndex - 1;
        return (i >= 0 && i < LyricsService.lines.length) ? LyricsService.lines[i].text : "";
    }
    readonly property string _line: sample ? "The words of the song go here" : LyricsService.currentLineText
    readonly property string _nextLine: {
        if (sample)
            return "The line after";
        const i = LyricsService.currentLineIndex + 1;
        return (i >= 0 && i < LyricsService.lines.length) ? LyricsService.lines[i].text : "";
    }

    component Line: Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        font.family: root._font
        font.italic: root._italic
        font.capitalization: root._manga ? Font.AllUppercase : Font.MixedCase
    }

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width
        spacing: 8

        // One layer for the three lines: the halo, or in Neon the glow.
        layer.enabled: true
        layer.effect: DropShadow {
            horizontalOffset: root._manga ? 3 : 0
            verticalOffset: root._manga ? 3 : (tone.lightBehind || root._neon ? 0 : 1)
            // Tight around the letters, so it outlines them rather than
            // blurs them.
            radius: root._neon ? 14 : root._manga ? 0 : 6 // style-check: ok the shadow's blur, not a corner
            samples: root._neon ? 29 : 13
            spread: root._neon ? 0.3 : root._manga ? 1 : Math.max(0.3, tone.haloSpread)
            color: root._neon ? Theme.selected : tone.haloColor
        }

        Line {
            text: root._prevLine
            color: root._otherColor
            opacity: root._otherOpacity
            font.pixelSize: root._otherSize
            font.weight: root._otherWeight
        }

        Line {
            id: current
            text: (root._terminal ? "> " : "") + root._line + (root._terminal && cursor.on ? " ▌" : root._terminal ? "  " : "")
            font.pixelSize: root._activeSize
            font.weight: root._weight
            // Outline: hollow letters, drawn by their edge in the ink.
            color: root._outline ? "transparent" : root._ink
            style: root._outline || root._manga ? Text.Outline : Text.Normal
            styleColor: root._outline ? root._ink : tone.haloColor
            rotation: root._manga ? -2 : 0

            // A small "pop" when the line moves on.
            transform: Scale {
                id: popScale
                origin.x: current.width / 2
                origin.y: current.height / 2
            }
            Connections {
                target: LyricsService
                function onCurrentLineIndexChanged() {
                    popAnim.restart();
                }
            }
            SequentialAnimation {
                id: popAnim
                NumberAnimation {
                    targets: [popScale]
                    properties: "xScale,yScale"
                    to: 0.92
                    duration: 90
                    easing.type: Easing.OutQuad
                }
                NumberAnimation {
                    targets: [popScale]
                    properties: "xScale,yScale"
                    to: 1.0
                    duration: 180
                    easing.type: Easing.OutBack
                }
            }
        }

        Line {
            text: root._nextLine
            color: root._otherColor
            opacity: root._otherOpacity
            font.pixelSize: root._otherSize
            font.weight: root._otherWeight
        }
    }

    // Terminal: a blinking cursor after the line.
    Timer {
        id: cursor
        property bool on: true
        running: root._terminal && root.visible
        repeat: true
        interval: 530
        onTriggered: on = !on
    }

    // ── What is behind the lines ──────────────────────────────────
    WallpaperTone {
        id: tone
        target: root
    }
    Timer {
        running: true
        interval: 1000
        onTriggered: root._waitedEnough = true
    }

    // Called by DesktopSlot when it is moved: the wallpaper behind it is
    // looked at again.
    function _measureLater() {
        tone.measureLater();
    }
}
