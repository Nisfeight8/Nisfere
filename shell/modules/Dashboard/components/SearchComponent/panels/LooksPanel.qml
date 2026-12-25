import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The "@theme" page: the user's saved themes, see Looks. It stays open after
// picking, so the change can be seen and another one tried.
Item {
    id: root
    property real uiScale: 1.0
    property string searchText: ""

    readonly property var looks: {
        const q = root.searchText.trim().toLowerCase();
        return Looks.list.filter(look => look.name.toLowerCase().includes(q));
    }

    // By id: the list is replaced every time one of them is applied.
    property string _highlightedId: ""
    readonly property int _index: {
        const picked = looks.findIndex(look => look.id === _highlightedId);
        return picked !== -1 ? picked : Math.max(0, looks.findIndex(look => Looks.isSelected(look)));
    }
    on_IndexChanged: grid.positionViewAtIndex(_index, GridView.Contain)

    function navigate(delta) {
        if (looks.length > 0)
            _highlightedId = looks[Math.max(0, Math.min(looks.length - 1, _index + delta))].id;
    }
    // The arrows, in the grid: up and down by rows (see SearchComponent).
    function navigateGrid(dx, dy) {
        if (looks.length > 0)
            _highlightedId = looks[GridNav.move(_index, looks.length, grid.columns, dx, dy)].id;
    }
    // A second Enter on the same one is "done".
    function activateSelected() {
        if (looks.length === 0)
            return;
        if (Looks.isSelected(looks[_index]))
            ShellState.closeDashboard();
        else
            _pick(looks[_index]);
    }
    function _pick(look) {
        _highlightedId = look.id;
        if (!Looks.isSelected(look))
            Looks.apply(look.id);
    }

    Component.onCompleted: Looks.fetch()
    Component.onDestruction: Looks.error = ""

    implicitWidth: 860 * uiScale
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 14 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            spacing: 10 * root.uiScale

            Column {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale

                Text {
                    text: "Themes"
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                }
                Text {
                    text: Looks.error !== "" ? Looks.error : "Wallpaper, colors, style and bar together"
                    color: Looks.error !== "" ? Theme.color1 : Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: Looks.error !== "" ? 1 : 0.5
                }
            }
            TextButton {
                compact: false
                Layout.preferredWidth: 110 * root.uiScale
                Layout.preferredHeight: 32 * root.uiScale
                visible: Looks.undoName !== ""
                icon: "undo-2"
                label: "Undo"
                enabled: !Looks.busy
                tooltipText: "Back to how it was before " + Looks.undoName
                uiScale: root.uiScale
                onTapped: Looks.undo()
            }
            TextButton {
                compact: false
                Layout.preferredWidth: 110 * root.uiScale
                Layout.preferredHeight: 32 * root.uiScale
                icon: "settings"
                label: "Manage"
                tooltipText: "Save, import or get more themes"
                uiScale: root.uiScale
                onTapped: {
                    ShellState.settingsTab = "looks";
                    ShellState.openSettings(ShellState.activeScreenName);
                }
            }
        }

        EmptyState {
            Layout.fillWidth: true
            visible: root.looks.length === 0
            uiScale: root.uiScale
            icon: Looks.list.length === 0 ? "wand-sparkles" : "search-x"
            title: Looks.list.length === 0 ? "No themes yet" : "No matching themes"
            hint: Looks.list.length === 0 ? "Save your own or get a ready-made one from Manage" : "Try a different search"
        }

        GridView {
            id: grid

            readonly property int columns: 3
            readonly property real gap: 14 * root.uiScale
            // Two rows, and a bit of the third to show that there are more.
            readonly property real rows: Math.min(2.3, Math.ceil(count / columns))

            Layout.fillWidth: true
            // The gap is part of every cell, also of the last one in a row.
            Layout.rightMargin: -gap
            Layout.preferredHeight: rows * cellHeight
            visible: count > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / columns)
            cellHeight: 190 * root.uiScale
            model: root.looks

            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight

                LookPreview {
                    width: parent.width - grid.gap
                    height: parent.height - grid.gap
                    look: cell.modelData
                    selected: Looks.isSelected(cell.modelData)
                    highlighted: cell.index === root._index
                    uiScale: root.uiScale
                    onTapped: root._pick(cell.modelData)
                }
            }
        }
    }
}
