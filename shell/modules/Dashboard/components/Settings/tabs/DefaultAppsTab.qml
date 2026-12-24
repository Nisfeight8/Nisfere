import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Which app opens what: links, folders and kinds of files, and the
// terminal. The work is done by DefaultApps.
Item {
    id: root
    property real uiScale: 1.0

    Component.onCompleted: DefaultApps.refresh()

    // One kind: its name and the app now, over the apps that can do it.
    component Kind: ColumnLayout {
        id: kind
        property string title: ""
        property string icon: ""
        // [{ label, icon, on, pick: function }]
        property var options: []
        readonly property var _current: options.find(o => o.on) ?? null
        Layout.fillWidth: true
        Layout.leftMargin: 20 * root.uiScale
        Layout.rightMargin: 20 * root.uiScale
        spacing: 8 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            spacing: 10 * root.uiScale

            LucideIcon {
                icon: kind.icon
                size: 18 * root.uiScale
                color: Theme.foreground
            }
            Text {
                Layout.fillWidth: true
                text: kind.title
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
            }
            Text {
                text: kind._current ? kind._current.label : "Not set"
                color: kind._current ? Theme.selected : Theme.foreground
                opacity: kind._current ? 1 : 0.5
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                font.bold: kind._current !== null
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale
            visible: kind.options.length > 0

            Repeater {
                model: kind.options
                delegate: PickFrame {
                    id: pill
                    required property var modelData
                    width: pillRow.implicitWidth + 20 * root.uiScale
                    height: 32 * root.uiScale
                    radius: Math.min(Theme.radiusSmall, 10) * root.uiScale
                    selected: modelData.on
                    hovered: pillHover.hovered

                    Row {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 6 * root.uiScale

                        Image {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pill.modelData.icon !== ""
                            source: pill.modelData.icon
                            width: 18 * root.uiScale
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
                            font.pixelSize: Theme.fontCaption * root.uiScale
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
        Text {
            visible: kind.options.length === 0
            text: "No installed app says it opens these"
            color: Theme.foreground
            opacity: 0.5
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
        }
    }

    CustomScrollView {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: footer.visible ? footer.top : parent.bottom
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 18 * root.uiScale

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 4 * root.uiScale
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 2 * root.uiScale

                Text {
                    text: "Default Apps"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: "What opens links, folders and files, for every app that asks the system, and for SUPER + B, SUPER + E and SUPER + Return."
                    color: Theme.foreground
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }

            Repeater {
                model: DefaultApps.ready ? DefaultApps.kinds : []
                delegate: Kind {
                    required property var modelData
                    title: modelData.title
                    icon: modelData.icon
                    options: {
                        const kind = modelData;
                        const current = DefaultApps.currentOf(kind);
                        return DefaultApps.choicesFor(kind).map(app => ({
                                    label: app.name,
                                    icon: app.icon,
                                    on: app.id === current,
                                    pick: () => DefaultApps.setDefault(kind, app.id)
                                }));
                    }
                }
            }

            Kind {
                title: "Terminal"
                icon: "square-terminal"
                options: DefaultApps.terminals.map(t => ({
                            label: t.name,
                            icon: t.icon,
                            on: t.program === DefaultApps.currentTerminal,
                            pick: () => DefaultApps.setTerminal(t.program, t.name)
                        }))
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 10 * root.uiScale
            }
        }
    }

    // What the last pick did.
    Text {
        id: footer
        visible: DefaultApps.message !== ""
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20 * root.uiScale
        anchors.rightMargin: 20 * root.uiScale
        height: 40 * root.uiScale
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: DefaultApps.message
        color: DefaultApps.messageIsError ? Theme.color1 : Theme.selected
        font.family: Theme.fontName
        font.pixelSize: Theme.fontBody * root.uiScale
    }
}
