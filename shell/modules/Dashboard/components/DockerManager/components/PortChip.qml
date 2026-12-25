import QtQuick
import qs.core
import qs.services

// A published port, "8080→80"; a click opens it in the browser. An exposed
// port that isn't published (public 0) shows as "80/tcp" and does nothing.
Rectangle {
    id: root

    property real uiScale: 1.0
    required property var port // {public, private, type, ip}
    readonly property bool published: (port.public ?? 0) > 0

    implicitWidth: label.implicitWidth + 12 * uiScale
    implicitHeight: 18 * uiScale
    radius: Theme.roundEnds(height)
    color: published && hover.hovered ? Qt.rgba(Theme.color4.r, Theme.color4.g, Theme.color4.b, 0.28) : Qt.rgba(Theme.color4.r, Theme.color4.g, Theme.color4.b, (published ? 0.12 : 0.05) * (Theme.enableWidgetBorders ? 1 : 1.6))
    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
    border.color: Qt.rgba(Theme.color4.r, Theme.color4.g, Theme.color4.b, published ? 0.45 : 0.2)

    Text {
        id: label
        anchors.centerIn: parent
        color: root.published ? Theme.color4 : Theme.foregroundAlt
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
        text: root.published ? root.port.public + "→" + root.port.private + (root.port.type !== "tcp" ? "/" + root.port.type : "") : root.port.private + "/" + root.port.type
    }
    // A MouseArea, not a TapHandler: it keeps the click, so a row under
    // the chip doesn't open its details too.
    MouseArea {
        id: hover
        readonly property bool hovered: containsMouse
        anchors.fill: parent
        enabled: root.published
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: DockerService.openPort(root.port)
    }
    StyledToolTip {
        visible: hover.hovered
        text: "Open " + DockerService.portUrl(root.port)
    }
}
