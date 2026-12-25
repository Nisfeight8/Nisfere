import QtQuick
import qs.core
import qs.services

// A published port, "8080→80"; a click opens it in the browser. An exposed
// port that isn't published (public 0) shows as "80/tcp" and does nothing.
Tag {
    id: root

    required property var port // {public, private, type, ip}
    readonly property bool published: (port.public ?? 0) > 0

    implicitHeight: 18 * uiScale
    tint: published ? Theme.color4 : Theme.foregroundAlt
    highlighted: published && hover.hovered
    fontSize: Theme.fontCaption * 0.9
    text: published ? port.public + "→" + port.private + (port.type !== "tcp" ? "/" + port.type : "") : port.private + "/" + port.type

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
