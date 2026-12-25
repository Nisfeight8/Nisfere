import QtQuick
import QtQuick.Effects
import qs.core
import qs.services
import "visualizer"

// style-check: draws the music visualizer on the wallpaper

// The sound over the wallpaper, drawn the way the shell's style draws
// things: bars of several kinds, a wave, lightning, blocks or an ink sketch. It
// grows from the edge it is nearest to (see WallpaperMusic): up from the
// bottom, down from the top, or both ways from the middle.
//
// It only draws: whether cava runs at all is up to AudioVisualizer.
Item {
    id: root

    // "up", "down" or "center".
    property string direction: "center"
    // A still sample instead of the sound: for arranging with nothing on.
    property bool sample: false

    readonly property string _style: StyleSettings.style

    // The values, 0..1, mirrored so the bass is in the middle. They rise at
    // once and fall back more slowly, the same for every kind of drawing.
    property var levels: []

    // At most this many values (0: all of them): neighbours are averaged,
    // for a small drawing that has no room for every one.
    property int maxLevels: 0

    readonly property real _rawMax: 1000

    function _fewer(values) {
        const k = maxLevels > 0 ? Math.ceil(values.length * 2 / maxLevels) : 1;
        if (k <= 1)
            return values;
        const out = [];
        for (let i = 0; i < values.length; i += k) {
            let sum = 0;
            let count = 0;
            for (let j = i; j < Math.min(i + k, values.length); j++, count++)
                sum += values[j];
            out.push(sum / count);
        }
        return out;
    }

    function _update() {
        if (sample) {
            const half = [];
            // As many as cava gives (see assets/cava.conf), so the sample
            // is as wide as the real thing.
            for (let i = 0; i < 48; i++)
                half.push(0.15 + 0.7 * Math.abs(Math.sin(i * 0.225 + 0.6)) * (1 - i / 68));
            const fewer = _fewer(half);
            levels = fewer.slice().reverse().concat(fewer);
            return;
        }
        const bars = _fewer(AudioVisualizer.bars ?? []);
        if (bars.length === 0) {
            levels = [];
            return;
        }
        const n = bars.length;
        const old = levels.length === n * 2 ? levels : null;
        const next = new Array(n * 2);
        for (let i = 0; i < n; i++) {
            const v = Math.max(0, Math.min(1, bars[i] / _rawMax));
            // Bass in the middle: left half reversed, right half as is.
            for (const at of [n - 1 - i, n + i]) {
                const was = old ? old[at] : 0;
                next[at] = v > was ? was + (v - was) * 0.7 : was + (v - was) * 0.25;
            }
        }
        levels = next;
    }

    Connections {
        target: AudioVisualizer
        enabled: !root.sample
        function onBarsChanged() {
            root._update();
        }
    }
    onSampleChanged: _update()
    Component.onCompleted: _update()

    // Faded in after the first frame, so it never pops in. The sample is
    // only a hint of where it goes.
    property bool _shown: false
    opacity: _shown ? (sample ? 0.6 : 1) : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 250
            easing.type: Easing.OutCubic
        }
    }
    Timer {
        running: true
        interval: 16
        onTriggered: root._shown = true
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({
                material: wave,
                aurora: aurora,
                neon: lightning,
                terminal: blocks,
                paper: ink,
                minimal: lines,
                outline: outlined,
                frosted: frosted,
                manga: manga
            })[root._style] ?? glass
    }

    // ── One for each style ────────────────────────────────────────
    Component {
        id: glass
        VisBars {
            levels: root.levels
            direction: root.direction
            barRadius: 4
            baseColor: Theme.foreground
            peakColor: Theme.selected
        }
    }
    Component {
        id: frosted
        VisBars {
            levels: root.levels
            direction: root.direction
            barRadius: 6
            maxBarWidth: 18
            spacing: 4
            baseColor: Theme.selected
            peakColor: Theme.foreground
            peakMix: 0.4
            fillOpacity: 0.45
            borderWidth: 1
            borderColor: Qt.rgba(1, 1, 1, 0.45)
        }
    }
    Component {
        id: lines
        VisBars {
            levels: root.levels
            direction: root.direction
            barRadius: 1
            minBarWidth: 2
            maxBarWidth: 2
            spacing: 14
            baseColor: Theme.foreground
            peakColor: Theme.selected
            peakMix: 0.5
            fillOpacity: 0.8
        }
    }
    Component {
        id: outlined
        VisBars {
            levels: root.levels
            direction: root.direction
            barRadius: 3
            maxBarWidth: 16
            spacing: 5
            outlined: true
            borderWidth: 2
            baseColor: Theme.foreground
            peakColor: Theme.selected
            peakMix: 0.9
        }
    }
    Component {
        id: manga
        VisBars {
            levels: root.levels
            direction: root.direction
            barRadius: 0
            maxBarWidth: 16
            spacing: 6
            baseColor: Theme.selected
            peakColor: Theme.selected
            borderWidth: 2
            borderColor: "black"
            shadowOffset: 4
            shadowColor: "black"
        }
    }
    Component {
        id: wave
        VisWave {
            levels: root.levels
            direction: root.direction
            fillColor: Theme.selected
            fillOpacity: 0.75
            strokeColor: Qt.tint(Theme.selected, Qt.rgba(1, 1, 1, 0.35))
            strokeWidth: 2
        }
    }
    Component {
        id: aurora
        // Two soft waves in the two colors of the style, one over the other.
        Item {
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 0.5
                blurMax: 24
            }

            VisWave {
                anchors.fill: parent
                levels: root.levels
                direction: root.direction
                fillColor: Theme.selected
                fillColor2: Theme.accent2
                fillOpacity: 0.55
            }
            VisWave {
                anchors.fill: parent
                levels: root.levels.slice().reverse()
                direction: root.direction
                reach: 0.7
                fillColor: Theme.accent2
                fillColor2: Theme.selected
                fillOpacity: 0.5
            }
        }
    }
    Component {
        id: lightning
        VisLightning {
            levels: root.levels
            direction: root.direction
            color: Theme.selected
            color2: Theme.accent2
        }
    }
    Component {
        id: blocks
        VisTiles {
            levels: root.levels
            direction: root.direction
            shape: "blocks"
            color: Theme.selected
            maxBarWidth: 16
            spacing: 4
        }
    }
    Component {
        id: ink
        // An ink sketch on paper: a firm line, a lighter pencil line a
        // little under it, and a pale wash below.
        Item {
            VisWave {
                anchors.fill: parent
                levels: root.levels
                direction: root.direction
                reach: 0.85
                fillOpacity: 0
                strokeColor: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.4)
                strokeWidth: 1
            }
            VisWave {
                anchors.fill: parent
                levels: root.levels
                direction: root.direction
                fillColor: Theme.foreground
                fillColor2: Theme.selected
                fillOpacity: 0.16
                strokeColor: Theme.foreground
                strokeWidth: 2.5
            }
        }
    }
}
