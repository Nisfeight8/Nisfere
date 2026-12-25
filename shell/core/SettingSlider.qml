import QtQuick
import QtQuick.Layouts
import qs.core

// A number setting: its name and value over a slider. value comes from
// the setting; moved hands back what the slider was moved to.
ColumnLayout {
    id: root

    property real uiScale: 1.0
    property string title: ""
    property string description: ""
    property real from: 0
    property real to: 1
    property real stepSize: 0
    property real value: 0
    property string unit: ""
    // Where the slider is now, while it moves too.
    readonly property real current: slider.value
    property string valueText: Math.round(current) + unit
    property alias slider: slider
    signal moved(real value)

    Layout.fillWidth: true
    spacing: 4 * uiScale

    RowLayout {
        Layout.fillWidth: true
        spacing: 8 * root.uiScale

        Text {
            Layout.fillWidth: true
            text: root.title
            color: Theme.foreground
            elide: Text.ElideRight
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
        }
        Text {
            text: root.valueText
            color: Theme.selected
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            font.bold: true
        }
    }
    CustomSlider {
        id: slider
        Layout.fillWidth: true
        uiScale: root.uiScale
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        onMoved: root.moved(value)
    }
    Text {
        visible: root.description !== ""
        Layout.fillWidth: true
        text: root.description
        color: Theme.foreground
        opacity: 0.5
        wrapMode: Text.WordWrap
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * root.uiScale
    }
}
