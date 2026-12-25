import QtQuick
import qs.core

// A small colored word beside a row's details ("in use", "×12", "not
// pushed"), with a dot before it for a state ("● Running") and a fainter
// detail after it ("· 2 hours"). Outlined where the style outlines; the
// fill alone shapes it where it doesn't. highlighted strengthens it, for a
// tag that can be clicked; icon goes after the words ("×3 ▾").
Rectangle {
    id: root

    property real uiScale: 1.0
    property color tint: Theme.foreground
    property alias text: label.text
    property string detail: ""
    property bool dot: false
    property bool bold: false
    // For a hash or a version, where each character counts.
    property bool mono: false
    property bool highlighted: false
    property string icon: ""
    property real fontSize: Theme.fontCaption * 0.85

    implicitWidth: row.implicitWidth + (dot ? 14 : 10) * uiScale
    implicitHeight: 16 * uiScale
    radius: Theme.roundEnds(height)
    color: Qt.rgba(tint.r, tint.g, tint.b, highlighted ? 0.28 : Theme.enableWidgetBorders ? 0.14 : 0.22)
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    border.color: Qt.rgba(tint.r, tint.g, tint.b, highlighted ? 0.6 : 0.4)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5 * root.uiScale

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.dot
            width: 6 * root.uiScale
            height: width
            radius: width / 2
            color: root.tint
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            color: root.tint
            font.bold: root.bold
            font.family: root.mono ? "monospace" : Theme.fontName
            font.pixelSize: root.fontSize * root.uiScale
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.detail !== ""
            color: root.tint
            opacity: 0.8
            font.family: Theme.fontName
            font.pixelSize: root.fontSize * root.uiScale
            text: "· " + root.detail
        }
        LucideIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            icon: root.icon
            size: Math.round(root.fontSize * root.uiScale)
            color: root.tint
        }
    }
}
