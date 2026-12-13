pragma ComponentBehavior: Bound
import QtQuick
import qs.core
import qs.services

FooterDrawer {
    id: root
    z: 10
    edge: ScreenLayouts.current.dashboard
    minPanelWidth: 250
    openedRequest: ShellState.dashboardOpened

    // Opens by hover too, except next to the bar: there the pointer passes
    // by all the time, and the clock opens it.
    toggleOnHover: edge !== Theme.barEdge
    // Only then it also closes when the pointer leaves, and not once it is
    // used for something to type in or to keep open.
    property bool _openedByHover: false
    closeOnLeave: _openedByHover && !ShellState.dashboardWantsOnDemandFocus
    closeDelay: 300 // enough to cross the gap to the footer

    function openByHover() {
        if (opened)
            return;
        ShellState.openDashboardTabs(screenName);
        _openedByHover = true;
    }
    onOpenedChanged: {
        if (!opened)
            _openedByHover = false;
    }
    Connections {
        target: ShellState
        function onDashboardActiveComponentChanged() {
            if (ShellState.dashboardActiveComponent !== "tabs")
                root._openedByHover = false;
        }
    }

    onCloseRequest: ShellState.closeDashboard()
    footerHeight: 36 * Theme.scaleFor(root.screen)
    footerComponent: Component {
        DashboardFooter {
        }
    }
    contentComponent: Component {
        DashboardContent {
            id: content
        }
    }
    readonly property Item footerMaskTarget: (footerLoadedItem && footerLoadedItem.contentRow) ? footerLoadedItem.contentRow : footerItem
}
