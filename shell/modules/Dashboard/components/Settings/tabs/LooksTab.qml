import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The user's own themes, see Looks.
Item {
    id: root
    property real uiScale: 1.0

    // The ready-made themes instead of the user's own.
    property bool _browsing: false
    readonly property var _shown: _browsing ? LookCatalog.list : Looks.list

    function _browse(on) {
        _browsing = on;
        if (on)
            LookCatalog.fetch();
    }

    readonly property var _sameName: Looks.findByName(nameField.text)

    function _save() {
        if (nameField.text.trim() !== "")
            Looks.save(nameField.text, _sameName !== null);
    }

    Component.onCompleted: Looks.fetch()
    // Not when it opens: an import that failed may just have reopened it.
    Component.onDestruction: Looks.error = ""

    Connections {
        target: Looks
        function onSaved() {
            nameField.text = "";
        }
    }

    CustomScrollView {
        anchors.fill: parent
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 14 * root.uiScale

            // ── Save ─────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 28 * root.uiScale
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 10 * root.uiScale

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2 * root.uiScale

                    Text {
                        text: "Save What You Have Now"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Keeps the wallpaper, colors, style, bar, gaps, borders, blur and shadows together"
                        color: Theme.foreground
                        opacity: 0.5
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        wrapMode: Text.Wrap
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8 * root.uiScale

                    SearchBar {
                        id: nameField
                        Layout.fillWidth: true
                        icon: "bookmark"
                        placeholderText: "Name of the theme"
                        input.maximumLength: 40
                        uiScale: root.uiScale
                        onAccepted: root._save()
                    }
                    TextButton {
                        compact: false
                        Layout.preferredWidth: 110 * root.uiScale
                        Layout.preferredHeight: nameField.height
                        icon: root._sameName ? "save-pen" : "save"
                        label: root._sameName ? "Replace" : "Save"
                        enabled: nameField.text.trim() !== "" && !Looks.busy
                        loading: Looks.busyAction === "save_look"
                        tooltipText: root._sameName ? "Replaces the theme with this name" : ""
                        uiScale: root.uiScale
                        onTapped: root._save()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: Looks.error !== ""
                    text: Looks.error
                    color: Theme.color1
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    wrapMode: Text.Wrap
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Saved themes ─────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                Layout.preferredHeight: 32 * root.uiScale

                Text {
                    Layout.fillWidth: true
                    text: root._browsing ? "Ready-Made Themes" : "Your Themes"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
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
                    visible: !root._browsing
                    icon: "file-down"
                    label: "Import"
                    enabled: !Looks.busy
                    loading: Looks.busyAction === "import_look"
                    tooltipText: "Add a theme from a .nisfere file"
                    uiScale: root.uiScale
                    onTapped: Looks.chooseImport(root.Window.window)
                }
                TextButton {
                    compact: false
                    Layout.preferredWidth: 110 * root.uiScale
                    Layout.preferredHeight: 32 * root.uiScale
                    visible: root._browsing
                    icon: "refresh-cw"
                    label: "Refresh"
                    enabled: !Looks.busy
                    loading: LookCatalog.loading
                    tooltipText: "Look for new themes now"
                    uiScale: root.uiScale
                    onTapped: LookCatalog.fetch(true)
                }
                TextButton {
                    compact: false
                    Layout.preferredWidth: 110 * root.uiScale
                    Layout.preferredHeight: 32 * root.uiScale
                    icon: root._browsing ? "arrow-left" : "download"
                    label: root._browsing ? "Back" : "Get More"
                    tooltipText: root._browsing ? "Your themes" : "Ready-made themes to install"
                    uiScale: root.uiScale
                    onTapped: root._browse(!root._browsing)
                }
            }

            // With nothing to show, the empty state below says it.
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                visible: root._browsing && LookCatalog.error !== "" && LookCatalog.list.length > 0
                text: LookCatalog.error
                color: Theme.color1
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                wrapMode: Text.Wrap
            }

            EmptyState {
                Layout.fillWidth: true
                visible: !root._browsing && Looks.list.length === 0
                uiScale: root.uiScale
                icon: "wand-sparkles"
                title: "No themes yet"
                hint: "Set things up the way you like and save them above, or get a ready-made one"
            }

            EmptyState {
                Layout.fillWidth: true
                visible: root._browsing && LookCatalog.list.length === 0
                uiScale: root.uiScale
                loading: LookCatalog.loading
                icon: LookCatalog.error !== "" ? "cloud-off" : "wand-sparkles"
                title: LookCatalog.loading ? "Looking for themes..." : LookCatalog.error !== "" ? "No themes to show" : "No themes yet"
                hint: LookCatalog.error
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                Layout.bottomMargin: 16 * root.uiScale
                visible: root._shown.length > 0
                columns: 2
                uniformCellWidths: true
                columnSpacing: 14 * root.uiScale
                rowSpacing: 14 * root.uiScale

                Repeater {
                    model: root._browsing ? [] : Looks.list

                    LookCard {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 190 * root.uiScale
                        look: modelData
                        uiScale: root.uiScale
                        onExportRequested: Looks.chooseExport(modelData, root.Window.window)
                    }
                }
                Repeater {
                    model: root._browsing ? LookCatalog.list : []

                    CatalogCard {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 190 * root.uiScale
                        look: modelData
                        uiScale: root.uiScale
                    }
                }
                // Keeps a single theme at the size of one column.
                Item {
                    Layout.fillWidth: true
                    visible: root._shown.length === 1
                }
            }
        }
    }
}
