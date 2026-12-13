import QtQuick
import qs.core
import qs.services

ControlButton {
    hasMore: true
    iconText: WindowLayouts.preset.icon
    isActive: WindowLayouts.current !== WindowLayouts.fallback
    subtitle: WindowLayouts.preset.label
    title: "Windows"

    onClicked: WindowLayouts.next()
    onMoreClicked: ShellState.controlCenterPageIndex = 4
}
