import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../components"

// One repository as a card: its size, whether a container uses it, and its
// tags as chips. A chip's × deletes that tag only (after asking).
Rectangle {
    id: root

    property real uiScale: 1.0
    // {name, images: [{id, ref, tag, size, sizeBytes, inUse, dangling}]}
    required property var group
    readonly property bool untagged: group.name === "<none>"
    readonly property bool inUse: group.images.some(i => i.inUse)
    readonly property string size: {
        const seen = {};
        let bytes = 0;
        for (const i of group.images)
            if (!seen[i.id]) {
                seen[i.id] = true;
                bytes += i.sizeBytes ?? 0;
            }
        return bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " GB" : Math.round(bytes / 1e6) + " MB";
    }

    // Refs whose delete is in flight.
    property var _deleting: ({})
    function _setDeleting(ref, on) {
        const next = Object.assign({}, _deleting);
        if (on)
            next[ref] = true;
        else
            delete next[ref];
        _deleting = next;
    }
    Connections {
        target: DockerService
        function onActionStarted(actionType, action, target) {
            if (actionType === "image" && action === "delete" && root.group.images.some(i => i.ref === target))
                root._setDeleting(target, true);
        }
        function onActionResult(actionType, action, target, success) {
            if (actionType === "image" && action === "delete" && root._deleting[target])
                root._setDeleting(target, false);
        }
    }

    width: parent.width
    implicitHeight: body.implicitHeight + 20 * uiScale
    radius: Theme.radius
    color: Theme.cardColor
    border.color: Theme.borderColor
    border.width: Theme.widgetBorderWidth

    ColumnLayout {
        id: body
        x: 12 * root.uiScale
        y: 10 * root.uiScale
        width: parent.width - 24 * root.uiScale
        spacing: 8 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            spacing: 10 * root.uiScale

            Rectangle {
                Layout.preferredWidth: 28 * root.uiScale
                Layout.preferredHeight: 28 * root.uiScale
                radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
                readonly property color tone: root.untagged ? Theme.color3 : Theme.color4
                color: Qt.rgba(tone.r, tone.g, tone.b, 0.16)
                LucideIcon {
                    anchors.centerIn: parent
                    icon: "layers"
                    size: 14 * root.uiScale
                    color: parent.tone
                }
            }
            Text {
                Layout.fillWidth: true
                color: Theme.foreground
                elide: Text.ElideMiddle
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                text: root.untagged ? "Untagged" : root.group.name
            }
            TagPill {
                visible: root.inUse
                uiScale: root.uiScale
                tint: Theme.color10
                text: "in use"
            }
            TagPill {
                visible: root.untagged
                uiScale: root.uiScale
                tint: Theme.color3
                text: "dangling"
            }
            Text {
                color: Theme.foregroundAlt
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                text: root.size
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            Repeater {
                model: root.group.images
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool busy: !!root._deleting[modelData.ref]
                    readonly property bool lit: chipArea.containsMouse || closeArea.containsMouse
                    readonly property color tone: modelData.inUse ? Theme.color10 : Theme.foregroundAlt

                    implicitWidth: chipRow.implicitWidth + 16 * root.uiScale
                    implicitHeight: 26 * root.uiScale
                    radius: Theme.roundEnds(height)
                    opacity: busy ? 0.45 : 1
                    color: lit ? Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, Theme.enableWidgetBorders ? 0.08 : 0.12) : Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, Theme.enableWidgetBorders ? 0.04 : 0.07)
                    border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
                    border.color: Qt.rgba(Theme.borderColor.r, Theme.borderColor.g, Theme.borderColor.b, 0.8)

                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                    }
                    StyledToolTip {
                        visible: chipArea.containsMouse
                        text: chip.modelData.id + " · " + chip.modelData.size + (chip.modelData.inUse ? " · used by a container" : "")
                    }

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 6 * root.uiScale

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6 * root.uiScale
                            height: width
                            radius: width / 2
                            color: chip.tone
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            text: root.untagged ? chip.modelData.id : chip.modelData.tag
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.foregroundAlt
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
                            text: chip.modelData.size
                        }
                        // Delete, shown under the pointer.
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16 * root.uiScale
                            height: width
                            radius: Theme.roundEnds(width)
                            opacity: chip.lit && !chip.busy ? 1 : 0
                            color: closeArea.containsMouse ? Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.25) : "transparent"
                            LucideIcon {
                                anchors.centerIn: parent
                                icon: chip.busy ? "loader-circle" : "x"
                                size: 11 * root.uiScale
                                color: closeArea.containsMouse ? Theme.color1 : Theme.foreground
                            }
                            MouseArea {
                                id: closeArea
                                anchors.fill: parent
                                enabled: !chip.busy
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DockerService.askConfirm("Delete image?", root.untagged ? "The untagged image " + chip.modelData.id + " is removed." : chip.modelData.ref + " is removed. Other tags of the same image stay.", "Delete", "image", "delete", chip.modelData.ref)
                            }
                        }
                    }
                }
            }
        }
    }
}
