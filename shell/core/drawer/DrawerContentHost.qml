import QtQuick
import Quickshell.Widgets
import qs.core
import qs.services

// Hosts the drawer's content: wraps it in a WrapperItem (for directional
// margins), loads/unloads it based on `opened`, and reports the loaded
// content's implicit size upward so the parent can size the window.
// Handles the "keep loaded briefly after close, then gc()" lifecycle.
Item {
    id: root

    property Component contentComponent
    property bool opened: false
    property bool preload: false

    property bool asynchronousLoad: true
    
    property int unloadDelay: ShellState.drawerDelayInterval

    property real marginTop: 0
    property real marginBottom: 0
    property real marginLeft: 0
    property real marginRight: 0

    // The size the panel takes. While content loads it has no size, or only
    // that of its first parts, and a panel that followed it would shrink and
    // grow back. So this stays on the last one until the new one is final.
    property real contentImplicitWidth: 0
    property real contentImplicitHeight: 0
    readonly property real _liveWidth: contentLoader.item?.implicitWidth ?? 0
    readonly property real _liveHeight: contentLoader.item?.implicitHeight ?? 0

    // Content that loads parts of itself asynchronously can expose its own
    // `contentReady`; otherwise being loaded is enough.
    readonly property bool _loaded: contentLoader.item !== null && (contentLoader.item.contentReady ?? true)

    // Loaded, and with its final size.
    property bool contentReady: false

    on_LoadedChanged: {
        if (!_loaded)
            contentReady = false;
    }
    on_LiveWidthChanged: _followSize()
    on_LiveHeightChanged: _followSize()

    // Content that grows later on, like a list, is followed right away.
    function _followSize() {
        if (contentReady && _loaded)
            _takeSize();
    }
    function _takeSize() {
        contentImplicitWidth = _liveWidth;
        contentImplicitHeight = _liveHeight;
    }

    // Layouts settle over the first frames after loading: wait until the
    // size is the same for two in a row.
    FrameAnimation {
        property real lastWidth: -1
        property real lastHeight: -1

        running: root._loaded && !root.contentReady
        onRunningChanged: lastWidth = lastHeight = -1
        onTriggered: {
            if (root._liveWidth === lastWidth && root._liveHeight === lastHeight) {
                root._takeSize();
                root.contentReady = true;
                return;
            }
            lastWidth = root._liveWidth;
            lastHeight = root._liveHeight;
        }
    }

    signal contentSizeChanged

    onOpenedChanged: {
        if (opened)
            unloadTimer.stop();
        else
            unloadTimer.restart();
    }

    Timer {
        id: unloadTimer
        interval: root.unloadDelay
        onTriggered: gc()
    }

    WrapperItem {
        id: contentWrapper
        anchors.fill: parent
        topMargin: root.marginTop
        bottomMargin: root.marginBottom
        leftMargin: root.marginLeft
        rightMargin: root.marginRight

        Loader {
            id: contentLoader
            active: root.preload || root.opened || unloadTimer.running
            asynchronous: root.asynchronousLoad
            sourceComponent: root.contentComponent

            onItemChanged: root.contentSizeChanged()
        }
    }

    Connections {
        target: contentLoader.item
        function onImplicitWidthChanged() {
            root.contentSizeChanged();
        }
        function onImplicitHeightChanged() {
            root.contentSizeChanged();
        }
    }
}
