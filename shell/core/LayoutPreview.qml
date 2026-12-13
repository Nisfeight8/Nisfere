import QtQuick
import qs.core
import qs.services

// One of the window layouts to pick (see WindowLayouts), with its windows
// drawn on a small screen.
PreviewCard {
    id: root

    required property string name
    readonly property var _layout: WindowLayouts.presets[name]

    label: _layout.label
    hint: _layout.hint
    selected: WindowLayouts.current === name
    onTapped: WindowLayouts.set(name)

    Item {
        id: screen
        anchors.fill: parent
        clip: true

        readonly property real _gap: 2 * root.uiScale

        Repeater {
            model: root._layout.tiles

            Rectangle {
                required property var modelData
                required property int index
                readonly property bool active: index === root._layout.tiles.length - 1

                x: modelData[0] * screen.width + screen._gap
                y: modelData[1] * screen.height + screen._gap
                width: modelData[2] * screen.width - screen._gap * 2
                height: modelData[3] * screen.height - screen._gap * 2
                radius: Math.min(Theme.radiusSmall, 6) * root.uiScale
                // Solid, for the ones that overlap.
                color: active && root.selected ? Theme.tint(Theme.popupColor, Theme.selected, 0.35) : Theme.tint(Theme.popupColor, Theme.foreground, active ? 0.18 : 0.06)
                border.width: 1
                border.color: active && root.selected ? Theme.selected : Theme.tint(Theme.popupColor, Theme.foreground, active ? 0.4 : 0.2)
            }
        }
    }
}
