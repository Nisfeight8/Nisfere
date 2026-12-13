import QtQuick
import qs.core
import qs.services

BarWidget {
    id: powererBtn
    useGradient: true
    padding: vertical ? 10 : 14

    LucideIcon {
        color: Theme.selected
        size: powererBtn.iconSize
        icon: "power"
    }

    HoverHandler {
        parent: powererBtn
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        parent: powererBtn
        onTapped: ShellState.powerMenuOpened = !ShellState.powerMenuOpened
    }
}