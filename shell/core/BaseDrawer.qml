import QtQuick
import Quickshell
import qs.core
import qs.services
import "drawer"

Item {
    id: root

    // Which screen this drawer instance belongs to — set explicitly by
    // whoever instantiates it (ScreenBorder.qml), same pattern as
    // triggerHovered below. Not every BaseDrawer user needs this
    // (OSD/NotificationPopup's `opened` has nothing to do with
    // activeScreenName at all), so it's just a plain fact exposed
    // here, unused unless a specific drawer's `opened` expression
    // references it.
    property var screen: null
    readonly property string screenName: screen?.name ?? ""

    // Externally, callers set openedRequest (simple — "what makes me
    // want to open", e.g. `openedRequest: ShellState.dashboardOpened`)
    // — the actual `opened` below combines that with a screen check,
    // but ONLY when a screen was actually provided. OSD/NotificationPopup
    // never set `screen:` (stays null), so their `opened` is just
    // `openedRequest` unchanged — this centralizes the multi-screen
    // gating in one place instead of repeating it in every drawer file
    // that does care about it (Dashboard/ControlCenter/SystemDrawer).
    property bool openedRequest: false
    readonly property bool opened: screen !== null ? (openedRequest && ShellState.activeScreenName === screenName) : openedRequest

    // ── Public API ───────────────────────────────────────────────────
    property int edge: Qt.LeftEdge
    property bool cornerMode: false
    property bool sidePanelMode: false
    property int cornerSecondaryEdge: Qt.TopEdge
    // What is taken on each side of the screen, see Theme.edgeInset().
    readonly property var _insetScreen: screen ?? QsWindow.window?.screen
    readonly property real _insetTop: Theme.edgeInset(Qt.TopEdge, _insetScreen)
    readonly property real _insetBottom: Theme.edgeInset(Qt.BottomEdge, _insetScreen)
    readonly property real _insetLeft: Theme.edgeInset(Qt.LeftEdge, _insetScreen)
    readonly property real _insetRight: Theme.edgeInset(Qt.RightEdge, _insetScreen)

    property real minPanelWidth: 0
    property real minPanelHeight: 0
    property real maxPanelWidth: -1
    property real maxPanelHeight: -1

    property bool asynchronousLoad: true
    property bool preload: false

    property Component contentComponent

    property bool _wasHovered: false

    property bool triggerHovered: false
    property bool toggleOnHover: true
    // Closes when the pointer leaves, after this long.
    property bool closeOnLeave: toggleOnHover
    property int closeDelay: 150
    // The pointer is on something else that belongs to the drawer.
    property bool extraHovered: false

    signal closeRequest

    readonly property bool isHorizontal: geometry.isHorizontal
    readonly property real panelWidth: geometry.panelWidth
    readonly property real panelHeight: geometry.panelHeight
    readonly property alias panelItem: panelItem

    // Was root's own property, driven by two inline Anim blocks — now
    // sourced from the shared OpenCloseOffset engine (see
    // core/anim/OpenCloseOffset.qml). Kept as a readonly alias so any
    // existing external `.offset` reads keep working unchanged.
    readonly property alias offset: motion.offset

    onOpenedChanged: {
        if (opened)
            _wasHovered = root.triggerHovered || contentHover.hovered;
        else
            _wasHovered = false;
        _updateReveal();
    }

    // The slide starts once the content is loaded and the panel has its
    // final size. Starting earlier made it slide and grow together.
    // Latched for as long as the drawer is open, so switching pages
    // inside it never closes it.
    property bool _reveal: false
    readonly property bool _contentReady: contentHost.contentReady
    on_ContentReadyChanged: _updateReveal()

    function _updateReveal() {
        if (!opened)
            _reveal = false;
        else if (_contentReady)
            _reveal = true;
    }

    // Failed content must not make the drawer look dead. Long enough for a
    // busy system: opening without the content shows an empty panel that
    // then grows.
    Timer {
        interval: 1000
        running: root.opened && !root._reveal
        onTriggered: root._reveal = true
    }

    onTriggerHoveredChanged: {
        if (triggerHovered && root.opened)
            root._wasHovered = true;
    }

    OpenCloseOffset {
        id: motion
        opened: root.opened && root._reveal
    }

    DrawerGeometry {
        id: geometry
        edge: root.edge
        cornerMode: root.cornerMode
        sidePanelMode: root.sidePanelMode
        cornerSecondaryEdge: root.cornerSecondaryEdge
        edgeInset: Theme.edgeInset(root.edge, root._insetScreen)

        minPanelWidth: root.minPanelWidth
        minPanelHeight: root.minPanelHeight
        maxPanelWidth: root.maxPanelWidth
        maxPanelHeight: root.maxPanelHeight

        contentWidth: contentHost.contentImplicitWidth
        contentHeight: contentHost.contentImplicitHeight

        offset: root.offset
    }

    anchors.fill: parent

    Timer {
        id: autoCloseTimer
        interval: root.closeDelay
        running: root.closeOnLeave && root.opened && root._wasHovered && !root.triggerHovered && !contentHover.hovered && !root.extraHovered
        onTriggered: root.closeRequest()
    }

    Item {
        id: panelItem
        height: {
            if (root.isHorizontal && !root.cornerMode) {
                if (root.sidePanelMode) {
                    return parent.height - root._insetTop - root._insetBottom;
                }
                return parent.height;
            }
            return root.panelHeight;
        }
        // height: (root.isHorizontal && !root.cornerMode) ? parent.height : root.panelHeight
        width: (!root.isHorizontal && !root.cornerMode) ? root.panelWidth : root.panelWidth

        clip: true
        visible: root.offset < 1
        opacity: Theme.floatingBar ? 1 - root.offset : 1

        x: {
            if (root.edge === Qt.LeftEdge)
                return root._insetLeft - geometry.slideDistanceH;
            if (root.edge === Qt.RightEdge)
                return parent.width - width - root._insetRight + geometry.slideDistanceH;

            if (root.cornerMode) {
                if (root.cornerSecondaryEdge === Qt.LeftEdge)
                    return root._insetLeft;
                if (root.cornerSecondaryEdge === Qt.RightEdge)
                    return parent.width - width - root._insetRight;
            }

            // In the middle of what the bar leaves free, like the windows.
            return Math.round(root._insetLeft + (parent.width - root._insetLeft - root._insetRight - width) / 2);
        }

        y: {
            if (root.edge === Qt.TopEdge)
                return root._insetTop - geometry.slideDistanceV;
            if (root.edge === Qt.BottomEdge)
                return parent.height - height - root._insetBottom + geometry.slideDistanceV;

            if (root.cornerMode) {
                if (root.cornerSecondaryEdge === Qt.TopEdge)
                    return root._insetTop;
                if (root.cornerSecondaryEdge === Qt.BottomEdge)
                    return parent.height - height - root._insetBottom;
            }
            if (root.sidePanelMode) {
                return root._insetTop;
            }
            return (parent.height - height) / 2;
        }

        HoverHandler {
            id: contentHover
            onHoveredChanged: {
                if (hovered && root.opened)
                    root._wasHovered = true;
            }
        }

        DrawerBackground {
            anchors.fill: parent
            edge: root.edge
            cornerMode: root.cornerMode
            sidePanelMode: root.sidePanelMode
            cornerSecondaryEdge: root.cornerSecondaryEdge
            opened: root.opened
            bgColor: Theme.background
        }

        DrawerContentHost {
            id: contentHost
            anchors.fill: parent
            contentComponent: root.contentComponent
            opened: root.opened
            preload: root.preload
            asynchronousLoad: root.asynchronousLoad

            marginTop: geometry._mTop
            marginBottom: geometry._mBottom
            marginLeft: geometry._mLeft
            marginRight: geometry._mRight
        }
    }
}
