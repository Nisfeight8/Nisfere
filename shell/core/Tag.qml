import QtQuick
import qs.core

// A small colored word beside a row's details ("in use", "×12", "not
// pushed"). Outlined where the style outlines; the fill alone shapes it
// where it doesn't.
Rectangle {
    id: root

    property real uiScale: 1.0
    property color tint: Theme.foreground
    property alias text: label.text

    implicitWidth: label.implicitWidth + 10 * uiScale
    implicitHeight: 16 * uiScale
    radius: Theme.roundEnds(height)
    color: Qt.rgba(tint.r, tint.g, tint.b, Theme.enableWidgetBorders ? 0.14 : 0.22)
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    border.color: Qt.rgba(tint.r, tint.g, tint.b, 0.4)

    Text {
        id: label
        anchors.centerIn: parent
        color: root.tint
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
    }
}
