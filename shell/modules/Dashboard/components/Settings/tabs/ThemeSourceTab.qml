import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    property string _themeSearch: ""

    readonly property var filteredThemes: {
        if (root._themeSearch === "")
            return ThemeActions.themes;
        const q = root._themeSearch.toLowerCase();
        return ThemeActions.themes.filter(t => t.name.toLowerCase().includes(q));
    }

    Component.onCompleted: ThemeActions.fetchThemes()

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        // ── Mode ─────────────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale

            SettingRow {
                uiScale: root.uiScale
                title: "Light Mode"
                ToggleSwitch {
                    checked: ThemeState.mode === "light"
                    uiScale: root.uiScale
                    onToggled: ThemeActions.toggleMode()
                }
            }
        }

        // ── Color schemes ────────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale
            title: "Color Schemes"

            SearchBar {
                Layout.fillWidth: true
                placeholderText: "Search color schemes..."
                uiScale: root.uiScale
                onTextChanged: root._themeSearch = text
            }
            EmptyState {
                readonly property bool noneAtAll: ThemeActions.themes.length === 0

                Layout.fillWidth: true
                visible: root.filteredThemes.length === 0
                uiScale: root.uiScale
                icon: noneAtAll ? "swatch-book" : "search-x"
                title: noneAtAll ? "No color schemes found" : "No matching color schemes"
                hint: noneAtAll ? "" : "Try a different search"
            }
            Flow {
                Layout.fillWidth: true
                spacing: 10 * root.uiScale

                Repeater {
                    model: root.filteredThemes

                    delegate: ColumnLayout {
                        required property var modelData
                        readonly property bool isSelected: ThemeState.sourceType === "static" && ThemeState.sourceName === modelData.name

                        spacing: 4 * root.uiScale
                        width: 110 * root.uiScale

                        Rectangle {
                            id: swatchBox
                            Layout.preferredWidth: 110 * root.uiScale
                            Layout.preferredHeight: 70 * root.uiScale
                            radius: Theme.radius
                            color: modelData.colors.background ?? Theme.backgroundAlt
                            border.width: isSelected ? Theme.strongBorderWidth : Theme.widgetBorderWidth
                            border.color: isSelected ? Theme.selected : Theme.borderColor
                            clip: true

                            Row {
                                anchors.centerIn: parent
                                spacing: 3 * root.uiScale

                                Repeater {
                                    model: [1, 2, 3, 4, 5, 6]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: 12 * root.uiScale
                                        height: 12 * root.uiScale
                                        radius: Theme.radiusSmall / 2
                                        color: swatchBox.parent.modelData.colors["color" + modelData] ?? "#888888" // style-check: ok a missing color, not a style
                                    }
                                }
                            }

                            HoverHandler {
                                id: themeHover
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                onTapped: ThemeActions.setColors(modelData.name, ThemeState.mode)
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.selected
                                opacity: themeHover.hovered && !isSelected ? 0.12 : 0
                                radius: Theme.radius
                                Behavior on opacity {
                                    Anim {
                                        type: Anim.FastEffects
                                    }
                                }
                            }
                        }
                        Text {
                            Layout.preferredWidth: 110 * root.uiScale
                            text: modelData.name
                            color: isSelected ? Theme.selected : Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }
        }
    }
}
