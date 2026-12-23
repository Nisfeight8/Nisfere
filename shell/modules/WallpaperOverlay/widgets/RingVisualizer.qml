import QtQuick
import qs.services

// The music effects of the desktop, in a ring: around the cover in the
// dashboard. The same drawing as on the desktop (see WallpaperVisualizer),
// growing up from the bottom of a strip, which a shader then wraps round,
// so every style looks here as it does there: the strip's bottom is the
// inside of the ring, its middle (the bass) the top.
//
// It only draws while music plays: whether cava runs is up to
// AudioVisualizer.
Item {
    id: root

    // Where the ring starts, out from the middle; it ends at the edge.
    property real innerRadius: width / 4

    readonly property real _outer: Math.min(width, height) / 2
    readonly property bool _on: MediaService.isPlaying && _outer > innerRadius

    Loader {
        anchors.fill: parent
        active: root._on
        sourceComponent: Component {
            Item {
                // As long as the outside of the ring, so the outer ends
                // keep the look of the desktop; nearer the middle it is
                // pressed together.
                WallpaperVisualizer {
                    id: strip
                    width: Math.round(2 * Math.PI * root._outer)
                    height: Math.round(root._outer - root.innerRadius)
                    direction: "up"
                    // Room for half as many as on the desktop.
                    maxLevels: 48
                }
                ShaderEffectSource {
                    id: stripTexture
                    sourceItem: strip
                    hideSource: true
                    live: true
                    smooth: true
                }
                ShaderEffect {
                    anchors.centerIn: parent
                    width: root._outer * 2
                    height: width
                    // The strip fades in by its own opacity, which the
                    // texture leaves out.
                    opacity: strip.opacity
                    property variant source: stripTexture
                    property real inner: root.innerRadius / root._outer
                    fragmentShader: "visualizer/ring.frag.qsb"
                }
            }
        }
    }
}
