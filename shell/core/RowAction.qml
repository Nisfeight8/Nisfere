import QtQuick
import qs.core

// A list row's button: the theme's text color at rest, so it reads on every
// style, and its own color (accent) only under the pointer, red for what
// removes.
IconButton {
    property real uiScale: 1.0
    size: 26 * uiScale
    iconSize: Math.round(15 * uiScale)
    variant: IconButton.Ghost
    idleOpacity: 0.8
}
