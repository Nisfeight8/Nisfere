import QtQuick
import Quickshell.Widgets
import qs.core
import qs.services

// A whole theme drawn small: its wallpaper with the bar where it would be,
// and its colors. What is put inside goes on top of the drawing.
PreviewCard {
    id: root

    // From Looks.list or LookCatalog.list.
    required property var look

    readonly property var _shell: look.settings.shell
    readonly property var _layout: ScreenLayouts.presets[_shell.screenLayout] ?? ScreenLayouts.presets[ScreenLayouts.fallback]
    readonly property int _barEdge: _layout.bar
    readonly property bool _floating: _shell.barStyle === "islands"

    label: look.name
    hint: [Styles.get(_shell.style).label, _layout.label, _floating ? "Floating bar" : "", look.mode === "light" ? "Light" : "Dark"].filter(part => part !== "").join(" · ")

    ClippingRectangle {
        id: screen
        anchors.fill: parent
        radius: Math.min(Theme.radiusSmall, 6) * root.uiScale
        color: root.look.colors.background

        Image {
            anchors.fill: parent
            // Empty when the preview of a theme could not be downloaded.
            source: root.look.wallpaper ? "file://" + encodeURI(root.look.wallpaper).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // Decode near the shown size, not the wallpaper's full size.
            sourceSize.width: 300 * root.uiScale
            sourceSize.height: 170 * root.uiScale
        }

        // The bar: one piece, or three when it floats.
        Grid {
            readonly property bool vertical: root._barEdge === Qt.LeftEdge || root._barEdge === Qt.RightEdge
            readonly property real inset: root._floating ? 4 * root.uiScale : 0
            readonly property real length: (vertical ? screen.height : screen.width) - 2 * inset
            readonly property int pieces: root._floating ? 3 : 1
            readonly property real thickness: 9 * root.uiScale

            id: bar
            columns: vertical ? 1 : pieces
            spacing: 14 * root.uiScale
            x: root._barEdge === Qt.RightEdge ? screen.width - width - inset : inset
            y: root._barEdge === Qt.BottomEdge ? screen.height - height - inset : inset

            Repeater {
                model: bar.pieces

                Rectangle {
                    readonly property real along: (bar.length - (bar.pieces - 1) * bar.spacing) / bar.pieces
                    width: bar.vertical ? bar.thickness : along
                    height: bar.vertical ? along : bar.thickness
                    radius: root._floating ? bar.thickness / 2 : 0
                    color: root.look.colors.background
                }
            }
        }

        // Its wallpaper is a video, the picture is a frame of it.
        Rectangle {
            visible: !!root.look.video
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 6 * root.uiScale + (root._barEdge === Qt.LeftEdge ? bar.width + bar.inset : 0)
            anchors.topMargin: 6 * root.uiScale + (root._barEdge === Qt.TopEdge ? bar.height + bar.inset : 0)
            width: 18 * root.uiScale
            height: width
            radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.6)

            LucideIcon {
                anchors.centerIn: parent
                icon: "play"
                size: 10 * root.uiScale
                color: "white"
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: swatches.width + 14 * root.uiScale
            height: swatches.height + 12 * root.uiScale
            radius: Math.min(root.look.settings.shared.radius ?? 0, 24) * 0.4 * root.uiScale
            color: root.look.colors.background

            Row {
                id: swatches
                anchors.centerIn: parent
                spacing: 4 * root.uiScale

                Repeater {
                    model: ["accent", "color1", "color2", "color3", "color5", "color6"]

                    Rectangle {
                        required property string modelData
                        width: 11 * root.uiScale
                        height: width
                        radius: width / 2
                        color: root.look.colors[modelData]
                    }
                }
            }
        }
    }
}
