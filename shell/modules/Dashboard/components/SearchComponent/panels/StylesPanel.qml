import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The "@style" page: the shell's styles, where things are and the floating bar. It stays open
// after picking, so the change can be seen and another one tried.
Item {
    id: root
    property real uiScale: 1.0
    property string searchText: ""

    readonly property var names: {
        const q = root.searchText.trim().toLowerCase();
        return Styles.names.filter(n => Styles.get(n).label.toLowerCase().includes(q));
    }

    property string _highlighted: ThemeActions.currentStyle
    readonly property int _index: Math.max(0, names.indexOf(_highlighted))
    readonly property var _shown: names.length > 0 ? Styles.get(names[_index]) : null

    function navigate(delta) {
        if (names.length > 0)
            _highlighted = names[Math.max(0, Math.min(names.length - 1, _index + delta))];
    }
    // The arrows, in the grid: up and down by rows (see SearchComponent).
    function navigateGrid(dx, dy) {
        if (names.length > 0)
            _highlighted = names[GridNav.move(_index, names.length, cards.columns, dx, dy)];
    }
    // A second Enter on the same one is "done".
    function activateSelected() {
        if (names.length === 0)
            return;
        if (names[_index] === ThemeActions.currentStyle)
            ShellState.closeDashboard();
        else
            _pick(names[_index]);
    }
    function _pick(name) {
        _highlighted = name;
        ThemeActions.setStyle(name);
    }

    implicitWidth: 860 * uiScale
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 14 * root.uiScale

        Column {
            Layout.fillWidth: true
            spacing: 2 * root.uiScale

            Text {
                text: "Shell Style"
                color: Theme.foreground
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontTitle * root.uiScale
            }
            Text {
                text: root._shown ? root._shown.label + " · " + root._shown.hint : "No style with this name"
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                opacity: 0.5
            }
        }

        // Cards keep their size while the search narrows
        // them down.
        Grid {
            id: cards
            readonly property real cardWidth: (width - spacing * (columns - 1)) / columns
            readonly property real cardHeight: 130 * root.uiScale
            Layout.fillWidth: true
            columns: 4
            spacing: 12 * root.uiScale

            Repeater {
                model: Styles.names

                StylePreview {
                    required property string modelData
                    visible: root.names.includes(modelData)
                    width: cards.cardWidth
                    height: cards.cardHeight
                    preset: Styles.get(modelData)
                    selected: ThemeActions.currentStyle === modelData
                    highlighted: root.names[root._index] === modelData
                    showHint: false
                    uiScale: root.uiScale
                    onTapped: root._pick(modelData)
                }
            }
        }

        Text {
            text: "Screen Layout"
            color: Theme.foreground
            font.bold: true
            font.family: Theme.fontName
            font.pixelSize: Theme.fontTitle * root.uiScale
        }
        Row {
            Layout.fillWidth: true
            Layout.preferredHeight: 130 * root.uiScale
            spacing: cards.spacing

            Repeater {
                model: ScreenLayouts.names

                ScreenLayoutPreview {
                    required property string modelData
                    width: cards.cardWidth
                    height: cards.cardHeight
                    name: modelData
                    showHint: false
                    uiScale: root.uiScale
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale
                Text {
                    text: "Floating Bar"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                }
                Text {
                    Layout.fillWidth: true
                    text: "Separate islands instead of one bar and a frame"
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }
            ToggleSwitch {
                checked: Theme.floatingBar
                uiScale: root.uiScale
                onToggled: ThemeActions.setFloatingBar(!checked)
            }
        }
    }
}
