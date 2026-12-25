import QtQuick

// style-check: draws the music visualizer's bars

// One bar per value, spread over the width. Most styles draw these, each
// in its own way: rounded or square, filled or outlined, with a hard
// shadow or not.
Item {
    id: root

    // 0..1 each, see WallpaperVisualizer.
    required property var levels
    // "up" from the bottom, "down" from the top, or "center".
    required property string direction

    property real barRadius: 4
    property real minBarWidth: 3
    property real maxBarWidth: 20
    property real spacing: 3
    property color baseColor: "white"
    property color peakColor: "white"
    // How far a loud bar goes toward peakColor.
    property real peakMix: 0.75
    property real fillOpacity: 1
    property bool outlined: false
    property real borderWidth: 0
    property color borderColor: "transparent"
    // A hard shadow, down and to the right, as far as this.
    property real shadowOffset: 0
    property color shadowColor: "black"

    readonly property int _count: levels.length
    readonly property real _barWidth: {
        if (_count === 0)
            return minBarWidth;
        const room = (width - spacing * (_count - 1)) / _count;
        return Math.max(minBarWidth, Math.min(maxBarWidth, room));
    }

    // At least `spacing`, more when the bars are at their widest, so
    // that they always reach from one edge to the other.
    readonly property real _spacing: _count > 1 ? Math.max(spacing, (width - _count * _barWidth) / (_count - 1)) : 0

    function _top(height) {
        return direction === "up" ? root.height - height : direction === "down" ? 0 : (root.height - height) / 2;
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: root._spacing

        Repeater {
            model: root._count

            Item {
                id: bar

                required property int index
                readonly property real level: root.levels[index] ?? 0
                readonly property real barHeight: Math.max(width, level * root.height)
                readonly property color tint: Qt.tint(root.baseColor, Qt.rgba(root.peakColor.r, root.peakColor.g, root.peakColor.b, level * root.peakMix))

                width: root._barWidth
                height: root.height

                Rectangle {
                    visible: root.shadowOffset > 0
                    x: root.shadowOffset
                    y: root._top(bar.barHeight) + root.shadowOffset
                    width: parent.width
                    height: bar.barHeight
                    radius: root.barRadius
                    color: root.shadowColor
                }
                Rectangle {
                    y: root._top(bar.barHeight)
                    width: parent.width
                    height: bar.barHeight
                    radius: root.barRadius
                    color: root.outlined ? "transparent" : Qt.rgba(bar.tint.r, bar.tint.g, bar.tint.b, root.fillOpacity)
                    border.width: root.outlined ? Math.max(1.5, root.borderWidth) : root.borderWidth
                    border.color: root.outlined ? bar.tint : root.borderColor
                }
            }
        }
    }
}
