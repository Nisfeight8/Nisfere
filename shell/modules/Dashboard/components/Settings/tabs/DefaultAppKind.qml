import QtQuick
import QtQuick.Layouts
import qs.core

// One kind (links, folders, a kind of file, the terminal): the app now,
// and the apps that can do it to pick from.
SettingsSection {
    id: kind

    // [{ label, icon, on, pick: function }]
    property var options: []
    readonly property var _current: options.find(o => o.on) ?? null

    spacing: 8 * uiScale
    description: options.length === 0 ? "No installed app says it opens these" : kind._current ? "Now: " + kind._current.label : "Not set"

    Flow {
        Layout.fillWidth: true
        spacing: 6 * kind.uiScale
        visible: kind.options.length > 0

        Repeater {
            model: kind.options
            delegate: PickFrame {
                id: pill
                required property var modelData
                width: pillRow.implicitWidth + 20 * kind.uiScale
                height: 32 * kind.uiScale
                radius: Math.min(Theme.radiusSmall, 10) * kind.uiScale
                selected: modelData.on
                hovered: pillHover.hovered

                Row {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: 6 * kind.uiScale

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pill.modelData.icon !== ""
                        source: pill.modelData.icon
                        width: 18 * kind.uiScale
                        height: width
                        sourceSize.width: width * 2
                        sourceSize.height: height * 2
                        asynchronous: true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: pill.modelData.label
                        color: pill.selected ? Theme.selected : Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * kind.uiScale
                        font.bold: pill.selected
                    }
                }
                HoverHandler {
                    id: pillHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: {
                        if (!pill.modelData.on)
                            pill.modelData.pick();
                    }
                }
            }
        }
    }
}
