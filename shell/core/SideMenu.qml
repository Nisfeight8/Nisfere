import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.core

Item {
    id: root

    property var menuModel: []
    property int currentIndex: 0
    property real uiScale: 1.0
    signal tabClicked(int tabIndex)

    // Default preferred width — callsites in a width-constrained
    // container (e.g. Productivity.qml on a small screen) should
    // override this via Layout.preferredWidth with a capped formula
    // instead of relying on this raw default, since 220 alone doesn't
    // know anything about how much total space its container actually
    // has.
    implicitWidth: 220 * uiScale

    // What the list shows: each entry with its index in menuModel, and a
    // heading wherever the entries' group changes (entries without one
    // get none).
    readonly property var _rows: {
        const rows = [];
        let group = "";
        root.menuModel.forEach((entry, index) => {
            if (entry.group && entry.group !== group) {
                group = entry.group;
                rows.push({
                    heading: group,
                    first: rows.length === 0
                });
            }
            rows.push({
                entry: entry,
                index: index
            });
        });
        return rows;
    }

    ListView {
        anchors.fill: parent
        model: root._rows
        spacing: 5 * root.uiScale
        clip: true
        interactive: true
        ScrollBar.vertical: CustomScrollBar {
            uiScale: root.uiScale
            
        }
        delegate: Item {
            id: row
            required property var modelData
            readonly property bool isHeading: modelData.heading !== undefined
            readonly property var entry: modelData.entry ?? {}

            width: ListView.view.width
            height: isHeading ? (modelData.first ? 22 : 34) * root.uiScale : 45 * root.uiScale

            property bool isHovered: itemHover.hovered
            property bool isSelected: !isHeading && root.currentIndex === modelData.index

            SectionLabel {
                visible: row.isHeading
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 12 * root.uiScale
                anchors.bottomMargin: 4 * root.uiScale
                uiScale: root.uiScale
                text: row.modelData.heading ?? ""
            }

            Rectangle {
                visible: !row.isHeading
                anchors.fill: parent
                // The selected one too, in the styles with filled controls.
                readonly property bool _filled: isSelected && Theme.filledControls
                color: _filled ? Theme.selected : Theme.foreground
                gradient: Theme.style.twoTone && _filled ? accentFill : null

                AccentGradient {
                    id: accentFill
                }
                opacity: _filled ? 0.18 : isHovered && !isSelected ? 0.05 : 0
                radius: Theme.radius
                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            RowLayout {
                visible: !row.isHeading
                anchors.fill: parent
                anchors.leftMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                LucideIcon {
                    icon: row.entry.icon ?? ""
                    size: 18 * root.uiScale
                    color: isSelected ? Theme.selected : Theme.foreground
                    opacity: isSelected ? 1.0 : (isHovered ? 0.8 : 0.4)

                    Behavior on color {
                        AnimColor {
                            type: Anim.DefaultEffects
                        }
                    }
                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: row.entry.title ?? ""
                    color: isSelected ? Theme.selected : Theme.foreground
                    font.bold: isSelected
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    elide: Text.ElideRight
                    opacity: isSelected ? 1.0 : (isHovered ? 0.8 : 0.4)

                    Behavior on color {
                        AnimColor {
                            type: Anim.DefaultEffects
                        }
                    }
                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 4 * root.uiScale
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.selected
                width: 3 * root.uiScale
                radius: 2 * root.uiScale
                opacity: isSelected && !Theme.filledControls ? 1 : 0
                height: isSelected ? parent.height * 0.5 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
                Behavior on height {
                    Anim {
                        type: Anim.FastSpatial
                    }
                }
            }

            HoverHandler {
                id: itemHover
                enabled: !row.isHeading
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                enabled: !row.isHeading
                onTapped: root.tabClicked(row.modelData.index)
            }
        }
    }
}
