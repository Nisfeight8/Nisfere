pragma ComponentBehavior: Bound
import QtQuick
import qs.core

// style-check: draws the password's dots

// One dot per typed character. New ones pop in with the accent color,
// deleted ones shrink away, and the rest glide to stay centered. Only
// knows how many there are, never the characters.
Item {
    id: root

    required property real uiScale
    required property int count
    property bool falling: false // the ones leaving drop, after a wrong password

    readonly property real _size: 10 * uiScale
    readonly property real _step: 17 * uiScale

    // Follows `count` smoothly, for the position of the whole row. When
    // the field is emptied the row stays, and the next one starts afresh.
    property real _shown: 0
    property int _lastCount: 0
    onCountChanged: {
        if (count > 0) {
            glide.enabled = _lastCount > 0;
            _shown = count;
        }
        _lastCount = count;
    }
    Behavior on _shown {
        id: glide
        Anim {
            type: Anim.StandardSmall
        }
    }
    // Centered, until it gets too long: then the end stays in view.
    readonly property real _rowWidth: _shown * _step
    readonly property real _rowX: _rowWidth <= width ? (width - _rowWidth) / 2 : width - _rowWidth

    clip: true

    Repeater {
        model: 64 // any more are typed, but not shown

        Item {
            id: dot
            required property int index
            readonly property bool present: index < root.count

            // 1 = in place, 0 = gone.
            property real reveal: 0
            property real flash: 0
            onPresentChanged: {
                if (present) {
                    leave.stop();
                    enter.restart();
                } else {
                    enter.stop();
                    leave.restart();
                }
            }

            x: root._rowX + index * root._step + (root._step - width) / 2
            y: (root.height - height) / 2 + (root.falling && !present ? (1 - reveal) * root.height / 2 : 0)
            width: root._size
            height: root._size
            visible: reveal > 0
            opacity: Math.min(1, reveal)
            scale: root.falling && !present ? 1 : reveal

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: root.falling && !dot.present ? Theme.color1 : Theme.foreground
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.selected
                opacity: dot.flash
            }

            ParallelAnimation {
                id: enter
                NumberAnimation {
                    target: dot
                    property: "reveal"
                    from: 0
                    to: 1
                    duration: AnimTokens.durationSmall
                    easing.type: Easing.OutBack
                    easing.overshoot: 3
                }
                NumberAnimation {
                    target: dot
                    property: "flash"
                    from: 1
                    to: 0
                    duration: AnimTokens.durationNormal
                    easing.type: Easing.InQuad
                }
            }
            NumberAnimation {
                id: leave
                target: dot
                property: "reveal"
                to: 0
                duration: root.falling ? AnimTokens.durationSlowEffects : AnimTokens.durationFastEffects
                easing.type: Easing.InQuad
            }
        }
    }
}
