pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.core

// style-check: draws the ring of arcs around the avatar

// Ring around the avatar that answers to the keyboard: an arc lights up
// on every key, it spins while the password is checked, closes when it
// was right and turns red when it was wrong.
Item {
    id: root

    required property real uiScale
    property bool checking: false
    property bool success: false
    property bool failed: false

    // Always somewhere random, so it says nothing about the key.
    function pulse(erased) {
        const arc = keyArcs.itemAt(_next);
        _next = (_next + 1) % keyArcs.count;
        arc.flash(erased ? Theme.color1 : Theme.selected);
    }
    property int _next: 0

    component Arc: Shape {
        id: arc
        property color color: Theme.selected
        property real sweep: 60

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: arc.color
            strokeWidth: 3 * root.uiScale
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: arc.width / 2
                centerY: arc.height / 2
                radiusX: arc.width / 2 - 2 * root.uiScale
                radiusY: radiusX
                startAngle: -90
                sweepAngle: arc.sweep
            }
        }
    }

    // A few, so that fast typing doesn't cut the previous ones short.
    Repeater {
        id: keyArcs
        model: 4

        Arc {
            id: keyArc
            opacity: 0

            function flash(c) {
                color = c;
                rotation = Math.random() * 360;
                fade.restart();
            }
            NumberAnimation {
                id: fade
                target: keyArc
                property: "opacity"
                from: 1
                to: 0
                duration: AnimTokens.durationLarge
                easing.type: Easing.InQuad
            }
        }
    }

    // Checking, and closing once it was right
    Arc {
        opacity: root.checking || root.success ? 1 : 0
        sweep: root.success ? 360 : 80

        Behavior on opacity {
            Anim {
                type: Anim.FastEffects
            }
        }
        Behavior on sweep {
            enabled: root.success
            Anim {
                type: Anim.StandardSmall
            }
        }
        RotationAnimation on rotation {
            running: root.checking && !root.success
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: AnimTokens.durationSpin
        }
    }

    Arc {
        color: Theme.color1
        sweep: 360
        opacity: root.failed ? 1 : 0

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }
}
