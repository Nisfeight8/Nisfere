import QtQuick
import QtQuick.Shapes
import qs.core

// A value along a line, the way the style draws values (its meter, see
// Styles): a rounded bar ("ring", the plain one), a thin line ("thin"), a
// see-through capsule with light edges ("frosted"), a fill inside an
// outline ("outlined"), a lit line ("glow"), the style's two colors
// ("gradient"), an ink stroke over a pencil line ("sketch"), a wave with a gap and a
// dot at the end ("wavy", as in Material 3), block characters ("text") or
// outlined pieces with a hard shadow ("segments"). Only draws:
// CustomSlider uses it for the music, other places on their own.
Item {
    id: root

    property real value: 0 // 0 to 1
    property color color: Theme.selected
    property color trackColor: Theme.backgroundAlt
    property real uiScale: 1
    // How thick the plain bar is.
    property real thickness: 3 * uiScale
    // The wave flows while something plays. When nothing does, it lies
    // flat, a straight line, as in Material 3 (`flat`, unless told
    // otherwise: a slider being dragged stops the flow but keeps the wave).
    property bool moving: false
    property bool flat: !moving
    property string kind: Theme.style.meter ?? "ring"
    // Something to grab, like the music: thicker, so it is easy to see
    // and to hit.
    property bool bold: false
    readonly property real _boost: bold ? 2 : 1

    readonly property real _v: Math.max(0, Math.min(1, value))

    readonly property bool _plain: !["wavy", "text", "segments", "frosted", "outlined", "glow", "gradient", "sketch"].includes(kind)
    readonly property color _faint: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.14)

    implicitWidth: 120 * uiScale
    implicitHeight: ({
            wavy: 10 * uiScale,
            text: textBar.implicitHeight,
            segments: 10 * uiScale,
            frosted: (bold ? 12 : 9) * uiScale,
            outlined: (bold ? 12 : 9) * uiScale,
            glow: 6 * _boost * uiScale,
            gradient: Math.max(4 * _boost * uiScale, thickness),
            sketch: (bold ? 12 : 8) * uiScale
        })[kind] ?? thickness

    // ── Plain, or thin ──────────────────────────────────────────
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: root._plain || root.kind === "thin"
        width: parent.width
        height: root.kind === "thin" ? Math.max(3, 3 * root._boost * root.uiScale) : root.thickness
        radius: Theme.roundEnds(height)
        color: root.kind === "thin" ? root._faint : root.trackColor

        Rectangle {
            width: parent.width * root._v
            height: parent.height
            radius: parent.radius
            color: root.color
        }
    }

    // ── Frosted: see-through, with a light edge ───────────────────
    Rectangle {
        anchors.fill: parent
        visible: root.kind === "frosted"
        radius: Theme.roundEnds(height)
        color: Qt.rgba(1, 1, 1, 0.07)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.35)

        Rectangle {
            width: Math.max(parent.height, parent.width * root._v)
            height: parent.height
            visible: root._v > 0.01
            radius: parent.radius
            color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.6)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.5)
        }
    }

    // ── Outlined: a fill inside an outline, with a margin ─────────
    Rectangle {
        anchors.fill: parent
        visible: root.kind === "outlined"
        radius: Theme.roundEnds(height)
        color: "transparent"
        border.width: Math.max(1, 1.5 * root.uiScale)
        border.color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.45)

        Rectangle {
            readonly property real inset: 2.5 * root.uiScale
            x: inset
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, (parent.width - inset * 2) * root._v)
            height: parent.height - inset * 2
            radius: Theme.roundEnds(height)
            color: root.color
        }
    }

    // ── Glow: a lit line on a faint one ───────────────────────────
    Item {
        anchors.fill: parent
        visible: root.kind === "glow"

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: Math.max(1, 1.5 * root._boost * root.uiScale)
            color: root._faint
        }
        // The light, then the line.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * root._v
            height: parent.height
            radius: height / 2
            color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.22)
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * root._v
            height: Math.max(3, 3 * root._boost * root.uiScale)
            radius: height / 2
            color: Qt.tint(root.color, Qt.rgba(1, 1, 1, 0.35))
        }
    }

    // ── Gradient: in the two colors of the style ──────────────────
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.kind === "gradient"
        width: parent.width
        height: parent.height
        radius: height / 2
        color: root.trackColor

        Rectangle {
            width: parent.width * root._v
            height: parent.height
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: root.color
                }
                GradientStop {
                    position: 1
                    color: Theme.accent2
                }
            }
        }
    }

    // ── Sketch: an ink stroke over a pencil line ──────────────────
    Item {
        anchors.fill: parent
        visible: root.kind === "sketch"

        readonly property color pencil: Theme.foreground
        readonly property real ink: (root.bold ? 6 : 4) * root.uiScale

        // Two pencil lines, not quite on top of each other.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 1
            color: Qt.rgba(parent.pencil.r, parent.pencil.g, parent.pencil.b, 0.4)
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1.5
            x: parent.width * 0.02
            width: parent.width * 0.96
            height: 1
            color: Qt.rgba(parent.pencil.r, parent.pencil.g, parent.pencil.b, 0.2)
        }
        // The ink, with a thin second stroke just peeking under its edge,
        // as a brush leaves.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * root._v
            height: parent.ink
            radius: height / 2
            color: root.color
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: parent.ink * 0.4
            x: parent.ink
            width: Math.max(0, parent.width * root._v - parent.ink * 2.5)
            height: Math.max(1, parent.ink * 0.3)
            radius: height / 2
            color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.45)
        }
    }

    // ── Wavy ──────────────────────────────────────────────────────
    Loader {
        anchors.fill: parent
        active: root.kind === "wavy"
        sourceComponent: Component {
            Item {
                id: wavy

                readonly property real line: 3 * root.uiScale
                // Eased between the wave and the straight line.
                property real amplitude: root.flat ? 0 : (height - line) / 2
                Behavior on amplitude {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
                readonly property real wavelength: 18 * root.uiScale
                readonly property real gap: 4 * root.uiScale
                readonly property real done: root._v * width
                property real shift: -wavelength / 2

                NumberAnimation on shift {
                    running: root.moving && root.visible
                    // Flowing forward, toward the end.
                    from: -wavy.wavelength
                    to: 0
                    duration: 1100
                    loops: Animation.Infinite
                }

                // The rest of the track, flat, with a dot at its end.
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.min(parent.width, wavy.done + wavy.gap)
                    width: Math.max(0, parent.width - x)
                    height: wavy.line
                    radius: height / 2
                    color: root.trackColor
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    width: wavy.line
                    height: width
                    radius: width / 2
                    color: root.color
                    visible: root._v < 0.98
                }

                // The part done: one long wave, drawn once, sliding under
                // a window as wide as the value.
                Item {
                    width: Math.max(0, wavy.done)
                    height: parent.height
                    clip: true

                    Shape {
                        x: wavy.shift
                        width: wavy.width + wavy.wavelength
                        height: wavy.height
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: root.color
                            strokeWidth: wavy.line
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg {
                                path: {
                                    const w = wavy.width + wavy.wavelength * 2;
                                    const mid = wavy.height / 2;
                                    let d = "";
                                    for (let x = 0; x <= w; x += 2) {
                                        const y = mid + wavy.amplitude * Math.sin(x / wavy.wavelength * 2 * Math.PI);
                                        d += (x === 0 ? "M " : " L ") + x + " " + y.toFixed(2);
                                    }
                                    return d;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Text ──────────────────────────────────────────────────────
    MeterText {
        id: textBar
        anchors.verticalCenter: parent.verticalCenter
        visible: root.kind === "text"
        width: parent.width
        cells: 0
        value: root._v
        color: root.color
        pixelSize: 11 * root.uiScale
    }

    // ── Segments ──────────────────────────────────────────────────
    Loader {
        anchors.fill: parent
        active: root.kind === "segments"
        sourceComponent: Component {
            Item {
                id: pieces

                readonly property real shadow: 2 * root.uiScale
                readonly property real gap: 3 * root.uiScale
                readonly property int count: Math.max(4, Math.round(width / (16 * root.uiScale)))
                readonly property real piece: (width - shadow - gap * (count - 1)) / count
                readonly property int filled: root._v <= 0.01 ? 0 : Math.max(1, Math.round(root._v * count))

                Repeater {
                    model: pieces.count

                    Item {
                        required property int index
                        x: index * (pieces.piece + pieces.gap)
                        width: pieces.piece
                        height: pieces.height - pieces.shadow

                        Rectangle {
                            x: pieces.shadow
                            y: pieces.shadow
                            width: parent.width
                            height: parent.height
                            color: Theme.shadowColor
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: parent.index < pieces.filled ? root.color : root.trackColor
                            border.color: Theme.borderColor
                            border.width: Math.max(1, 1.5 * root.uiScale)
                        }
                    }
                }
            }
        }
    }
}
