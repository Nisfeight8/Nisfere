import QtQuick
import qs.core
import qs.services

BaseDrawer {
    id: root
    z: 10
    cornerMode: true
    edge: ScreenLayouts.current.controlCenter.edge
    cornerSecondaryEdge: ScreenLayouts.current.controlCenter.corner
    openedRequest: ShellState.controlCenterOpened

    // Scaled so the drawer's minimum footprint stays resolution-
    // appropriate rather than pinned to a 1080p-tuned size — same
    // reasoning as TabsComponent's minContentWidth/Height.
    minPanelWidth: 480 * Theme.scaleFor(root.screen)
    minPanelHeight: 300 * Theme.scaleFor(root.screen)
    toggleOnHover: false

    onCloseRequest: ShellState.controlCenterOpened = false

    contentComponent: Component {
        ControlCenterContent {}
    }
}
