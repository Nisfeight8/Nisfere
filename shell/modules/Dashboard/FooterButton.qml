import QtQuick
import Quickshell
import qs.core

// Round button of the dashboard footer. The footer has no panel behind
// it, so this uses the background color of the drawers instead of the
// lighter one for cards.
IconButton {
    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)

    size: 40 * uiScale
    iconSize: 17 * uiScale
    variant: IconButton.Filled
    fillColor: Theme.background
    solidHover: true
    idleOpacity: 0.7
}
