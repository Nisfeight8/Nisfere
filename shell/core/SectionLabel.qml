import QtQuick
import qs.core

// A small bold heading over a group of controls.
Text {
    id: root
    property real uiScale: 1.0
    color: Theme.foreground
    font.family: Theme.fontName
    font.pixelSize: Theme.fontCaption * uiScale
    font.bold: true
    opacity: 0.5
}
