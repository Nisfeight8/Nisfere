import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// A style to pick, with a small drawing of how it looks: a card with an
// active and an inactive control. Drawn from the preset itself, so a new
// one in Styles.qml gets its preview for free.
Item {
    id: root

    required property var preset
    required property bool selected
    // Where the arrow keys are, in a list that has them.
    property bool highlighted: false
    property bool showHint: true
    required property real uiScale

    signal tapped

    // The drawing is about half the real size.
    readonly property real _radius: preset.radius * 0.5 * uiScale
    readonly property int _outline: preset.outline ? 1 : 0
    readonly property color _outlineColor: Theme.outlineFor(preset)

    implicitWidth: 200 * uiScale
    implicitHeight: 150 * uiScale
    scale: tap.pressed ? 0.98 : 1

    Behavior on scale {
        Anim {
            type: Anim.Press
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMedium
        color: (hover.hovered || root.highlighted) && !root.selected ? Theme.tint(Theme.background, Theme.foreground, 0.05) : Theme.background
        border.width: root.selected ? 2 : 1
        border.color: root.selected ? Theme.selected : root.highlighted ? Theme.tint(Theme.borderColor, Theme.foreground, 0.6) : Theme.borderColor

        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
        Behavior on border.color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12 * root.uiScale
        spacing: 8 * root.uiScale

        // ── Drawing ───────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: root._radius
            readonly property color _fill: Theme.tint(Theme.backgroundAlt, Theme.selected, root.preset.cardGradient ? 0 : root.preset.cardTint)
            color: Qt.rgba(_fill.r, _fill.g, _fill.b, root.preset.cardOpacity * root.preset.opacity)
            border.width: root._outline
            border.color: root._outlineColor

            // Stands in for the desktop behind a see-through style.
            Rectangle {
                anchors.fill: parent
                z: -1
                visible: root.preset.opacity < 1
                radius: parent.radius
                opacity: 0.55
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: Theme.selected
                    }
                    GradientStop {
                        position: 1
                        color: Theme.color5
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10 * root.uiScale
                spacing: 8 * root.uiScale

                Repeater {
                    model: 2

                    Rectangle {
                        id: control
                        required property int index
                        readonly property bool active: index === 0
                        readonly property bool filled: active && root.preset.filledControls

                        Layout.fillWidth: true
                        Layout.preferredHeight: 30 * root.uiScale
                        radius: filled ? height / 2 : root._radius * 0.7
                        color: filled ? Theme.selected : root.preset.cardOpacity === 0 ? "transparent" : Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.07)
                        border.width: root._outline
                        border.color: active && root.preset.activeOutline ? Theme.selected : root._outlineColor

                        Rectangle {
                            x: 8 * root.uiScale
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12 * root.uiScale
                            height: width
                            radius: width / 2
                            color: control.filled ? Theme.accentText : control.active ? Theme.selected : Theme.foreground
                            opacity: control.active ? 1 : 0.4
                        }
                        Rectangle {
                            x: 26 * root.uiScale
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - 10 * root.uiScale
                            height: 4 * root.uiScale
                            radius: height / 2
                            color: control.filled ? Theme.accentText : Theme.foreground
                            opacity: control.active ? 0.8 : 0.3
                        }
                    }
                }
            }
        }

        // ── Name ──────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            Text {
                Layout.fillWidth: true
                text: root.preset.label
                color: root.selected ? Theme.selected : Theme.foreground
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
            }
            LucideIcon {
                icon: "check"
                size: 14 * root.uiScale
                color: Theme.selected
                visible: root.selected
            }
        }
        Text {
            Layout.fillWidth: true
            visible: root.showHint
            text: root.preset.hint
            color: Theme.foreground
            elide: Text.ElideRight
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            opacity: 0.5
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        onTapped: root.tapped()
    }
}
