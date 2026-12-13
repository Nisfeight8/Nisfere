import Quickshell
import qs.core

// The 4 invisible windows that reserve screen space for the bar/bezels
// so other windows tile around them
// Exclusions.qml pattern (one small window per edge, each with its own
// unambiguous single-edge exclusiveZone).
Scope {
    id: root

    property var screen: null
    property real barHeight: Theme.scaledBarHeight(screen)
    property real bezelSize: Theme.screenBorderSize

    ExclusionZone {
        edge: Qt.TopEdge
        anchors.top: true
    }
    ExclusionZone {
        edge: Qt.BottomEdge
        anchors.bottom: true
    }
    ExclusionZone {
        edge: Qt.LeftEdge
        anchors.left: true
    }
    ExclusionZone {
        edge: Qt.RightEdge
        anchors.right: true
    }

    component ExclusionZone: PanelWindow {
        required property int edge
        readonly property bool _isBar: edge === Theme.barEdge
        readonly property bool _vertical: edge === Qt.LeftEdge || edge === Qt.RightEdge
        // Windows keep their own distance from the islands.
        readonly property real _size: !_isBar ? root.bezelSize : root.barHeight - (Theme.floatingBar ? Theme.edgeGap : 0)

        screen: root.screen
        visible: _isBar || !Theme.floatingBar
        implicitWidth: _vertical ? _size : 100
        implicitHeight: _vertical ? 100 : _size
        color: "transparent"
        mask: Region {}   // fully click-through — pure reservation, no visuals
    }
}
