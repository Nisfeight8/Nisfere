import QtQuick
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// Karaoke-style 3-line lyric display: faded previous line above, bold
// active line in the middle, faded next line below. Collapses to zero
// height/opacity when LyricsService has no match for the current
// track — harmless to always have mounted.
//
// Readability over the wallpaper: like the clock, the lines take the
// theme's light or dark color, whichever stands out more on the wallpaper
// behind them (see WallpaperTone). The active line keeps the accent color,
// moved toward that ink only as far as it needs to stand out. A soft halo
// in the other tone covers busy pictures.
Item {
    id: root

    property color activeColor: tone.readable(Theme.selected, 3)
    property color inactiveColor: tone.ink
    property int fontSizeActive: 24
    property int fontSizeInactive: 15
    property int lineSpacing: 8
    property real inactiveOpacity: 0.75

    anchors {
        left: parent.left
        right: parent.right
    }
    implicitHeight: LyricsService.hasLyrics ? column.implicitHeight : 0

    // Shown once its colors are known; after a second anyway, should the
    // wallpaper never be read.
    property bool _waitedEnough: false
    opacity: LyricsService.hasLyrics && (tone.measured || _waitedEnough) ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    readonly property string _prevLine: {
        const i = LyricsService.currentLineIndex - 1;
        return (i >= 0 && i < LyricsService.lines.length) ? LyricsService.lines[i].text : "";
    }
    readonly property string _nextLine: {
        const i = LyricsService.currentLineIndex + 1;
        return (i >= 0 && i < LyricsService.lines.length) ? LyricsService.lines[i].text : "";
    }

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width * 0.7
        spacing: root.lineSpacing

        layer.enabled: true
        layer.effect: DropShadow {
            horizontalOffset: 0
            verticalOffset: tone.lightBehind ? 0 : 2
            radius: 14
            samples: 29
            spread: tone.haloSpread
            color: tone.haloColor
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.family: Theme.fontName
            font.pixelSize: root.fontSizeInactive
            color: root.inactiveColor
            opacity: root.inactiveOpacity
            text: root._prevLine
        }

        Text {
            id: currentText
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.family: Theme.fontName
            font.pixelSize: root.fontSizeActive
            font.bold: true
            color: root.activeColor
            text: LyricsService.currentLineText

            // Small "pop" whenever the active line advances — cheap
            // and tasteful, avoids needing full crossfade/slide
            // machinery just to signal "new line arrived".
            transform: Scale {
                id: popScale
                origin.x: currentText.width / 2
                origin.y: currentText.height / 2
                xScale: 1
                yScale: 1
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

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.family: Theme.fontName
            font.pixelSize: root.fontSizeInactive
            color: root.inactiveColor
            opacity: root.inactiveOpacity
            text: root._nextLine
        }
    }

    // ── What is behind the lines ──────────────────────────────────
    // Where the three lines fall, the same size whatever they say, so it
    // is not measured again for every line.
    Item {
        id: band
        anchors.centerIn: parent
        width: column.width
        height: 110
    }
    WallpaperTone {
        id: tone
        target: band
    }
    Timer {
        running: true
        interval: 1000
        onTriggered: root._waitedEnough = true
    }

    // Called when the music effects are moved (see WallpaperMusic).
    function _measureLater() {
        tone.measureLater();
    }
}
