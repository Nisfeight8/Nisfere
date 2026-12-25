import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "../core"

// What was copied, newest first: text as itself, pictures as a thumbnail
// with their size. Enter or a click copies it back; on the row under the
// pointer or the keys, Copy and Delete (Shift+Delete). Clear all asks
// first.
Item {
    id: root
    property real uiScale: 1.0

    property string searchText: ""

    readonly property var filteredEntries: {
        const q = root.searchText.trim().toLowerCase();
        if (q === "")
            return ClipboardService.entries;
        return ClipboardService.entries.filter(e => e.image ? ("image " + e.image.format).toLowerCase().includes(q) : e.preview.toLowerCase().includes(q));
    }

    readonly property var results: root.filteredEntries.map((e, i) => ({
                id: "clip-" + e.id,
                title: e.image ? "Image · " + e.image.width + "×" + e.image.height : e.preview,
                subtitle: e.image ? e.image.format + " · " + e.image.size : "",
                icon: e.image ? "image" : "clipboard",
                thumbnail: e.thumbnail,
                actions: [
                    {
                        icon: "copy",
                        tooltip: "Copy",
                        trigger: () => root._copy(e.raw)
                    },
                    {
                        icon: "trash-2",
                        tooltip: "Delete (Shift+Delete)",
                        danger: true,
                        trigger: () => root._delete(e.raw, i)
                    }
                ],
                raw: e.raw
            }))

    function _copy(raw) {
        ClipboardService.copyEntry(raw);
        ShellState.closeDashboard();
    }

    // The row after it takes its place once the list is read again.
    property int _restoreIndex: -1
    function _delete(raw, index) {
        _restoreIndex = index;
        ClipboardService.deleteEntry(raw);
    }
    Connections {
        target: resultsList
        function onResultsChanged() {
            if (root._restoreIndex < 0)
                return;
            const index = Math.min(root._restoreIndex, root.results.length - 1);
            root._restoreIndex = -1;
            Qt.callLater(() => resultsList.positionAt(index));
        }
    }

    // Keys, from SearchComponent.
    function navigate(delta) {
        if (!dialog.isOpen)
            resultsList.navigate(delta);
    }
    function activateSelected() {
        if (dialog.isOpen)
            dialog.confirm();
        else
            resultsList.activateSelected();
    }
    function deleteSelected() {
        const r = root.results[resultsList.selectedIndex];
        if (r && !dialog.isOpen)
            root._delete(r.raw, resultsList.selectedIndex);
    }
    // True when it was the panel's: the dialog closes, not the search.
    function handleEscape() {
        if (!dialog.isOpen)
            return false;
        dialog.cancel();
        return true;
    }

    Component.onCompleted: ClipboardService.refresh()

    // Width fixed, scaled by uiScale (same as AppLauncherPanel). Height
    // from the header, divider and list, and room for the dialog while
    // it's open.
    implicitWidth: 420 * uiScale
    implicitHeight: Math.max(headerRow.implicitHeight + dividerRect.height + resultsList.implicitHeight + (mainColumn.spacing * 2) + (mainColumn.anchors.margins * 2), dialog.isOpen ? dialog.neededHeight : 0)

    ColumnLayout {
        id: mainColumn
        anchors.fill: parent
        anchors.margins: 12 * root.uiScale
        spacing: 8 * root.uiScale

        // ── Header ────────────────────────────────────────────────
        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            LucideIcon {
                icon: "clipboard-list"
                size: 14 * root.uiScale
                color: Theme.selected
            }

            Text {
                Layout.fillWidth: true
                leftPadding: 4 * root.uiScale
                text: ClipboardService.loading && ClipboardService.entries.length === 0 ? "Loading…" : ClipboardService.entries.length + " item" + (ClipboardService.entries.length !== 1 ? "s" : "")
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                font.bold: true
            }

            IconButton {
                icon: "refresh-cw"
                size: 30 * root.uiScale
                variant: IconButton.Filled
                tooltipText: "Refresh"
                spinning: ClipboardService.loading
                onTapped: ClipboardService.refresh()
            }

            TextButton {
                visible: ClipboardService.entries.length > 0
                uiScale: root.uiScale
                icon: "trash-2"
                label: "Clear all"
                tone: Theme.color1
                onTapped: dialog.ask("Clear the clipboard history?", "All " + ClipboardService.entries.length + " entries are deleted, pictures too. This can't be undone.", "Clear all", "wipe", null)
            }
        }

        InfoDivider {
            id: dividerRect
        }

        // ── List ──────────────────────────────────────────────────
        ResultsListView {
            id: resultsList
            Layout.fillWidth: true
            Layout.fillHeight: true
            uiScale: root.uiScale
            results: root.results
            loading: ClipboardService.loading && ClipboardService.entries.length === 0
            emptyIcon: root.searchText !== "" ? "search-x" : "clipboard"
            emptyText: root.searchText !== "" ? "No matching clipboard entries" : "No clipboard history"
            emptyHint: root.searchText !== "" ? "Try a different search" : "Whatever you copy shows up here"
            maxListHeight: 400 * root.uiScale
            onResultActivated: (r, index) => root._copy(r.raw)
        }
    }

    ConfirmDialog {
        id: dialog
        uiScale: root.uiScale
        onConfirmed: (op, arg) => {
            if (op === "wipe")
                ClipboardService.wipeAll();
        }
    }
}
