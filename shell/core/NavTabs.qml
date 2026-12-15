import QtQuick
import QtQuick.Layouts
import qs.core

Item {
    id: root
    property var tabModel: []
    property int currentIndex: 0
    property real uiScale: 1.0

    signal tabClicked(int tabIndex)

    property real spacing: 10 * root.uiScale

    readonly property real _tabWidth: (width - spacing * (tabModel.length - 1)) / Math.max(1, tabModel.length)

    implicitHeight: row.implicitHeight

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.spacing

        Repeater {
            model: root.tabModel

            delegate: Item {
                property bool isHovered: tabHover.hovered
                property bool isSelected: root.currentIndex === index

                width: root._tabWidth
                implicitHeight: content.implicitHeight + (12 * root.uiScale)

                RowLayout {
                    id: content
                    anchors.centerIn: parent
                    spacing: 8 * root.uiScale

                    LucideIcon {
                        icon: modelData.icon
                        size: 18 * root.uiScale
                        color: isSelected ? Theme.selected : Theme.foreground
                        opacity: isSelected ? 1.0 : (isHovered ? 0.8 : 0.4)
                        Behavior on color {
                            AnimColor {
                                type: Anim.FastEffects
                            }
                        }
                        Behavior on opacity {
                            Anim {
                                type: Anim.FastEffects
                            }
                        }
                    }

                    Text {
                        text: modelData.title
                        color: isSelected ? Theme.selected : Theme.foreground
                        font.bold: isSelected
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        opacity: isSelected ? 1.0 : (isHovered ? 0.8 : 0.4)
                        Behavior on color {
                            AnimColor {
                                type: Anim.FastEffects
                            }
                        }
                        Behavior on opacity {
                            Anim {
                                type: Anim.FastEffects
                            }
                        }
                    }
                }

                HoverHandler {
                    id: tabHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: root.tabClicked(index)
                }
            }
        }
    }

    // Slides between the tabs, by index and not by position, so it stays
    // in place while the panel resizes. One end moves faster than the
    // other, which makes it stretch on the way. Either a line under the
    // tab or, in the styles with filled controls, a pill behind it.
    Rectangle {
        readonly property bool _pill: Theme.filledControls
        readonly property real _inset: _pill ? 0 : root._tabWidth * 0.2
        z: -1
        property real lead: root.currentIndex
        property real trail: root.currentIndex
        readonly property real _step: root._tabWidth + root.spacing

        x: Math.min(lead, trail) * _step + _inset
        width: Math.abs(lead - trail) * _step + root._tabWidth - _inset * 2
        y: row.y + row.height - height
        height: _pill ? row.height : 3 * root.uiScale
        radius: Theme.roundEnds(height)
        color: _pill ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.18) : Theme.selected
        gradient: Theme.style.twoTone ? accentFill : null

        AccentGradient {
            id: accentFill
            alpha: Theme.filledControls ? 0.18 : 1
        }

        Glow {
            radius: parent.radius
        }

        Behavior on lead {
            Anim {
                type: Anim.StandardSmall
            }
        }
        Behavior on trail {
            Anim {
                type: Anim.Standard
            }
        }
    }
}
