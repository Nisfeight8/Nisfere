import QtQuick
import QtQuick.Layouts
import qs.core

// A title over a few pills to pick one from.
ColumnLayout {
    id: choices

    property real uiScale: 1.0
    property string title: ""
    // [{ label, on, pick: function }]
    property var options: []
    // While a change waits to be kept or reverted.
    property bool locked: false

    Layout.fillWidth: true
    spacing: 6 * uiScale

    Text {
        text: choices.title
        color: Theme.foreground
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * choices.uiScale
        opacity: 0.6
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6 * choices.uiScale

        Repeater {
            model: choices.options
            delegate: PickFrame {
                id: pill
                required property var modelData
                width: pillText.implicitWidth + 24 * choices.uiScale
                height: 30 * choices.uiScale
                radius: Math.min(Theme.radiusSmall, 10) * choices.uiScale
                selected: modelData.on
                hovered: pillHover.hovered && !choices.locked
                opacity: choices.locked ? 0.5 : 1

                Text {
                    id: pillText
                    anchors.centerIn: parent
                    text: pill.modelData.label
                    color: pill.selected ? Theme.selected : Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * choices.uiScale
                    font.bold: pill.selected
                }
                HoverHandler {
                    id: pillHover
                    cursorShape: choices.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
                }
                TapHandler {
                    enabled: !choices.locked
                    onTapped: pill.modelData.pick()
                }
            }
        }
    }
}
