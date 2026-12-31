import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services

Item {
    id: wsItem

    required property var modelData   // one of Compositor.workspaces

    readonly property bool isFocused: modelData.id === Compositor.focusedWorkspaceId
    readonly property var myWindows: modelData.toplevels.values
    readonly property int windowsCount: myWindows.length

    // Local ratios, same style as BarWidget's iconSize/fontSize —
    // this delegate has no BarWidget ancestor to inherit those from
    // (it's instantiated directly by Workspaces.qml's Repeater), so
    // it derives its own from Theme.barHeight for consistency.
    readonly property real _refHeight: Theme.barWidgetHeight(QsWindow.window?.screen)
    readonly property real glyphSizeFocused: Math.max(16, _refHeight * 0.75)
    readonly property real glyphSizeUnfocused: Math.max(12, _refHeight * 0.5)
    // Two of them have to fit next to each other in a vertical bar.
    readonly property real appIconSizeFocused: vertical ? _refHeight * 0.38 : Math.max(12, _refHeight * 0.5)
    readonly property real appIconSizeUnfocused: vertical ? _refHeight * 0.35 : Math.max(10, _refHeight * 0.44)

    // In a vertical bar the icons go below the glyph, two in a row.
    readonly property bool vertical: Theme.barVertical
    property int maxIcons: -1 // -1 = no limit
    readonly property var _shownWindows: maxIcons < 0 ? myWindows : myWindows.slice(0, maxIcons)

    implicitWidth: vertical ? _refHeight : content.implicitWidth + 16
    implicitHeight: vertical ? content.implicitHeight + 8 : _refHeight

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        // The focused one gets the sliding highlight of Workspaces.qml.
        color: hover.hovered && !wsItem.isFocused ? Theme.hoverFill(Theme.selected, Theme.backgroundAlt) : "transparent"
    }

    GridLayout {
        id: content
        anchors.centerIn: parent
        columns: wsItem.vertical ? 1 : -1
        rowSpacing: 0
        columnSpacing: 6

        // ── Workspace indicator glyph ─────────────────────────────
        Text {
            Layout.alignment: Qt.AlignCenter
            color: wsItem.isFocused ? Theme.selected : Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: wsItem.isFocused ? wsItem.glyphSizeFocused : wsItem.glyphSizeUnfocused
            text: {
                if (wsItem.isFocused)
                    return "󰮯";
                else
                    return "󰊠";
                return "";
            }
            Behavior on font.pixelSize {
                Anim {
                    type: Anim.Press
                }
            }
        }

        // ── App icons — real icons, always visible ────────────────
        Grid {
            Layout.alignment: Qt.AlignCenter
            visible: wsItem._shownWindows.length > 0
            rows: wsItem.vertical ? -1 : 1
            columns: wsItem.vertical ? Math.min(2, wsItem._shownWindows.length) : -1
            rowSpacing: 0
            columnSpacing: wsItem.vertical ? 3 : 5

            Repeater {
                model: wsItem._shownWindows

                delegate: Text {
                    id: iconWrap
                    required property var modelData

                    readonly property string appClass: {
                        if (modelData.wayland && modelData.wayland.appId)
                            return modelData.wayland.appId;
                        if (modelData.lastIpcObject && modelData.lastIpcObject.class)
                            return modelData.lastIpcObject.class;
                        return "";
                    }

                    color: Theme.selected
                    font.family: Theme.fontName
                    font.pixelSize: wsItem.isFocused ? wsItem.appIconSizeFocused : wsItem.appIconSizeUnfocused
                    text: Icons.getAppIcon(appClass)
                }
            }
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: wsItem.modelData.activate()
    }
}
