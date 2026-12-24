import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The "@emoji" page (Super+;): a grid of emoji to search by name. Arrows
// move over it, Enter or a click copies one and closes. With nothing typed,
// the ones picked last come first, and the groups above jump through the
// rest.
Item {
    id: root
    property real uiScale: 1.0
    property string searchText: ""

    readonly property bool _searching: searchText.trim() !== ""
    readonly property var _recent: _searching ? [] : EmojiService.recentEntries
    readonly property var shown: _searching ? EmojiService.search(searchText) : _recent.concat(EmojiService.all)

    property int _index: 0
    readonly property var _current: shown.length > 0 ? shown[Math.min(_index, shown.length - 1)] : null
    onSearchTextChanged: _moveTo(0)

    function _moveTo(index) {
        _index = Math.max(0, Math.min(shown.length - 1, index));
        grid.positionViewAtIndex(_index, GridView.Contain);
    }
    function navigate(delta) {
        _moveTo(_index + delta);
    }
    function navigateGrid(dx, dy) {
        _moveTo(GridNav.move(_index, shown.length, grid.columns, dx, dy));
    }
    function activateSelected() {
        if (_current)
            _pick(_current);
    }
    function _pick(entry) {
        EmojiService.pick(entry);
        ShellState.closeDashboard();
    }
    // The first emoji of a group, past the recent ones.
    function _jumpTo(groupName) {
        const at = EmojiService.all.findIndex(e => e.group === groupName);
        if (at < 0)
            return;
        _index = _recent.length + at;
        grid.positionViewAtIndex(_index, GridView.Beginning);
    }

    implicitWidth: 560 * uiScale
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            spacing: 12 * root.uiScale

            Text {
                text: root._current ? root._current.char : ""
                font.family: "Noto Color Emoji"
                font.pixelSize: 30 * root.uiScale
            }
            Column {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale
                Text {
                    text: "Emoji"
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                }
                Text {
                    width: parent.width
                    text: root._current ? root._current.name + " · Enter copies it" : ""
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.5
                }
            }
        }

        // Groups, while nothing is typed: lit for the one shown.
        Row {
            visible: !root._searching && EmojiService.available
            Layout.fillWidth: true
            spacing: 4 * root.uiScale

            Repeater {
                model: EmojiService.groups

                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool lit: root._current !== null && root._index >= root._recent.length && root._current.group === modelData.name
                    width: (column.width - parent.spacing * (EmojiService.groups.length - 1)) / EmojiService.groups.length
                    height: 30 * root.uiScale
                    radius: Theme.radiusSmall * root.uiScale
                    color: lit ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.18) : chipHover.hovered ? Theme.backgroundAlt : "transparent"

                    LucideIcon {
                        anchors.centerIn: parent
                        icon: chip.modelData.icon
                        size: 16 * root.uiScale
                        color: chip.lit ? Theme.selected : Theme.foreground
                        opacity: chip.lit || chipHover.hovered ? 1 : 0.55
                    }
                    HoverHandler {
                        id: chipHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root._jumpTo(chip.modelData.name)
                    }
                }
            }
        }

        GridView {
            id: grid
            readonly property int columns: Math.max(1, Math.floor(width / cellWidth))
            visible: root.shown.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: cellHeight * 6
            clip: true
            cellWidth: 46 * root.uiScale
            cellHeight: 46 * root.uiScale
            model: root.shown
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool lit: index === root._index
                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2 * root.uiScale
                    radius: Theme.radiusSmall * root.uiScale
                    color: cell.lit ? Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.22) : "transparent"
                    border.width: cell.lit ? Theme.widgetBorderWidth : 0
                    border.color: Theme.selected
                }
                Text {
                    anchors.centerIn: parent
                    text: cell.modelData.char
                    font.family: "Noto Color Emoji"
                    font.pixelSize: 26 * root.uiScale
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered)
                            root._index = cell.index;
                    }
                }
                TapHandler {
                    onTapped: root._pick(cell.modelData)
                }
            }
        }

        EmptyState {
            visible: root.shown.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 46 * root.uiScale * 6
            uiScale: root.uiScale
            icon: EmojiService.missing ? "package" : "search-x"
            title: EmojiService.missing ? "No emoji list" : EmojiService.available ? "No emoji with this name" : "Loading..."
            hint: EmojiService.missing ? "Install the unicode-emoji package" : ""
            loading: !EmojiService.missing && !EmojiService.available
        }
    }
}
