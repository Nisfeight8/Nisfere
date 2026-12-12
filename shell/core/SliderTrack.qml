import QtQuick
import qs.core

// Material look of a slider: two thick pieces with a thin upright handle
// between them, which gets thinner while held. Only draws it, so it also
// works as a plain level bar.
Item {
    id: root

    required property real position // 0 to 1
    required property real uiScale
    property color accent: Theme.selected
    property bool pressed: false
    property real thickness: 10 * uiScale

    readonly property real handleWidth: 4 * uiScale
    readonly property real _handleX: position * (width - handleWidth)
    readonly property real _gap: 4 * uiScale
    readonly property real _innerRadius: 2 * uiScale

    Rectangle {
        id: filled
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, root._handleX - root._gap)
        height: root.thickness
        visible: width > 0
        color: root.accent
        topLeftRadius: Math.min(width, height / 2)
        bottomLeftRadius: topLeftRadius
        topRightRadius: root._innerRadius
        bottomRightRadius: root._innerRadius
    }

    Rectangle {
        id: rest
        anchors.verticalCenter: parent.verticalCenter
        x: root._handleX + root.handleWidth + root._gap
        width: Math.max(0, root.width - x)
        height: root.thickness
        visible: width > 0
        color: Theme.tint(Theme.backgroundAlt, root.accent, 0.28)
        topLeftRadius: root._innerRadius
        bottomLeftRadius: root._innerRadius
        topRightRadius: Math.min(width, height / 2)
        bottomRightRadius: topRightRadius

        // Marks the end.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: (root.thickness - width) / 2
            width: 4 * root.uiScale
            height: width
            radius: width / 2
            color: root.accent
            visible: parent.width > root.thickness
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root._handleX + (root.handleWidth - width) / 2
        width: root.pressed ? root.handleWidth / 2 : root.handleWidth
        height: root.height
        radius: width / 2
        color: root.accent

        Behavior on width {
            Anim {
                type: Anim.FastEffects
            }
        }
    }
}
