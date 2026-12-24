import QtQuick
import qs.core

// A key on the keyboard, for showing shortcuts.
Rectangle {
    id: chip

    required property string label
    property real uiScale: 1.0
    // A key that was changed from its default.
    property bool accent: false

    implicitWidth: Math.max(chipText.implicitWidth + 12 * uiScale, 24 * uiScale)
    implicitHeight: 22 * uiScale
    radius: Math.min(Theme.radiusSmall, 6) * uiScale
    color: accent ? Theme.tint(Theme.backgroundAlt, Theme.selected, 0.25) : Theme.backgroundAlt
    border.width: 1
    border.color: accent ? Theme.selected : Theme.borderColor

    Text {
        id: chipText
        anchors.centerIn: parent
        text: chip.label
        color: chip.accent ? Theme.selected : Theme.foreground
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * chip.uiScale
        font.bold: true
    }
}
