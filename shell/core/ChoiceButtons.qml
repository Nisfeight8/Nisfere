import QtQuick
import QtQuick.Layouts
import qs.core

// One choice out of a few, as a row of buttons (All | Mine | System): the
// chosen one filled in the accent, the others plain. model: [{key, label,
// icon}]; fill shares the row's width out evenly, buttonWidth gives them
// one width, else each is as wide as its words.
RowLayout {
    id: root

    property real uiScale: 1.0
    property var model: []
    property string current: ""
    property bool fill: false
    property real buttonWidth: 0
    property bool compact: false
    signal chosen(string key)

    spacing: 6 * uiScale

    Repeater {
        model: root.model
        delegate: TextButton {
            required property var modelData
            Layout.fillWidth: root.fill
            Layout.preferredWidth: root.fill ? 1 : root.buttonWidth > 0 ? root.buttonWidth : implicitWidth
            uiScale: root.uiScale
            compact: root.compact
            icon: modelData.icon ?? ""
            label: modelData.label ?? ""
            tooltipText: modelData.tooltip ?? ""
            variant: root.current === modelData.key ? TextButton.Solid : TextButton.Plain
            onTapped: root.chosen(modelData.key)
        }
    }
}
