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

    SettingsPage {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: footer.visible ? footer.top : parent.bottom
        anchors.bottomMargin: footer.visible ? 12 * root.uiScale : 0
        uiScale: root.uiScale

        SettingsSection {
            uiScale: root.uiScale
            title: "Default Apps"
            description: "What opens links, folders and files, for every app that asks the system, and for SUPER + B, SUPER + E and SUPER + Return."
        }

        Repeater {
            model: DefaultApps.ready ? DefaultApps.kinds : []
            delegate: DefaultAppKind {
                required property var modelData
                uiScale: root.uiScale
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

        DefaultAppKind {
            uiScale: root.uiScale
            title: "Terminal"
            icon: "square-terminal"
            options: DefaultApps.terminals.map(t => ({
                        label: t.name,
                        icon: t.icon,
                        on: t.program === DefaultApps.currentTerminal,
                        pick: () => DefaultApps.setTerminal(t.program, t.name)
                    }))
        }
    }

    // What the last pick did.
    Banner {
        id: footer
        visible: DefaultApps.message !== ""
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 12 * root.uiScale
        uiScale: root.uiScale
        tone: DefaultApps.messageIsError ? Theme.color1 : Theme.selected
        icon: DefaultApps.messageIsError ? "triangle-alert" : "check"
        dismissible: false
        text: DefaultApps.message
    }
}
