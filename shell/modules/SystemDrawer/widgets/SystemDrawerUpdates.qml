import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.core
import qs.services

// Arch updates in the system drawer: what the last check found, the
// packages with their old and new versions, and the log while they update.
Item {
    id: root
    property real uiScale: 1.0

    implicitWidth: col.implicitWidth
    implicitHeight: col.implicitHeight

    readonly property string _state: {
        if (UpdateService.loading)
            return "Checking...";
        if (UpdateService.updateRunning)
            return "Updating...";
        if (UpdateService.checkError)
            return "Check failed";
        if (!UpdateService.lastCheck)
            return "Not checked yet";
        const n = UpdateService.count;
        return n > 0 ? n + " update" + (n !== 1 ? "s" : "") + " available" : "System up to date";
    }

    // Where the new version starts to differ from the old one, taken back
    // to the start of that part (after a '.', '-', ':' or '+'), so
    // 6.12.3-1 → 6.12.4-1 marks "4-1" and not only "4".
    function _changeAt(oldV, newV) {
        let i = 0;
        while (i < oldV.length && i < newV.length && oldV[i] === newV[i])
            i++;
        while (i > 0 && ".-:+".indexOf(newV[i - 1]) === -1)
            i--;
        return i;
    }

    // The old versions take the width of the longest, so the arrows line up.
    FontMetrics {
        id: versionMetrics
        font.family: Theme.fontName
        font.pixelSize: Theme.fontCaption * root.uiScale
    }
    readonly property real _oldWidth: Math.ceil(UpdateService.updates.reduce((w, u) => Math.max(w, versionMetrics.advanceWidth(u.current ?? "")), 0))

    ColumnLayout {
        id: col
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8 * root.uiScale

        // ── Header row ────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            LucideIcon {
                icon: "package-open"
                size: 16 * root.uiScale
                color: Theme.foreground
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: root._state
                    color: UpdateService.checkError && !UpdateService.loading ? Theme.color1 : Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: UpdateService.lastCheck ? "Checked " + UpdateService.lastCheck : ""
                    color: Theme.foreground
                    opacity: 0.5
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    elide: Text.ElideRight
                }
            }

            RowAction {
                uiScale: root.uiScale
                size: 30 * root.uiScale
                iconSize: Math.round(16 * root.uiScale)
                icon: "refresh-cw"
                tooltipText: "Check for updates"
                enabled: !UpdateService.loading && !UpdateService.updateRunning
                spinning: UpdateService.loading
                onTapped: UpdateService.refresh()
            }

            RowAction {
                uiScale: root.uiScale
                size: 30 * root.uiScale
                iconSize: Math.round(16 * root.uiScale)
                icon: "x"
                accent: Theme.color1
                visible: UpdateService.updateLog.length > 0 && !UpdateService.updateRunning
                tooltipText: "Clear the log"
                onTapped: UpdateService.clearLog()
            }

            TextButton {
                uiScale: root.uiScale
                variant: TextButton.Primary
                icon: "circle-fading-arrow-up"
                label: "Update"
                visible: UpdateService.count > 0 && !UpdateService.updateRunning
                tooltipText: "Update every package (asks for your password)"
                onTapped: UpdateService.runUpdates()
            }
        }

        Text {
            Layout.fillWidth: true
            visible: UpdateService.checkError !== "" && !UpdateService.loading
            text: UpdateService.checkError
            color: Theme.color1
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            wrapMode: Text.WordWrap
        }

        // ── Live update log ───────────────────────────────────────
        Card {
            Layout.fillWidth: true
            Layout.preferredHeight: 120 * root.uiScale
            visible: UpdateService.updateLog.length > 0
            radius: Theme.radiusMedium
            clip: true

            ListView {
                id: logView
                anchors {
                    fill: parent
                    margins: 8 * root.uiScale
                }
                model: UpdateService.updateLog
                spacing: 2 * root.uiScale
                clip: true

                onCountChanged: Qt.callLater(() => positionViewAtEnd())

                ScrollBar.vertical: CustomScrollBar {
                    uiScale: root.uiScale
                }
                delegate: Text {
                    required property string modelData
                    width: logView.width
                    text: modelData
                    color: modelData.startsWith("Error") || modelData.includes("failed") ? Theme.color1 : modelData.includes("✓") || modelData.includes("up to date") ? Theme.color2 : Theme.foreground
                    font.family: "monospace"
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    wrapMode: Text.WordWrap
                    opacity: 0.9
                }
            }
        }

        // ── Packages ──────────────────────────────────────────────
        ListView {
            id: packageList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(UpdateService.count * 24 * root.uiScale, 144 * root.uiScale)
            visible: UpdateService.count > 0 && UpdateService.updateLog.length === 0
            model: UpdateService.updates
            clip: true
            ScrollBar.vertical: CustomScrollBar {
                uiScale: root.uiScale
            }
            delegate: RowLayout {
                id: pkg
                required property var modelData
                readonly property string oldV: modelData.current ?? ""
                readonly property string newV: modelData.new ?? ""
                readonly property int at: root._changeAt(oldV, newV)

                width: packageList.width
                height: 24 * root.uiScale
                spacing: 8 * root.uiScale

                Text {
                    Layout.fillWidth: true
                    text: pkg.modelData.name
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    elide: Text.ElideRight
                }
                Text {
                    Layout.preferredWidth: root._oldWidth
                    horizontalAlignment: Text.AlignRight
                    text: pkg.oldV
                    color: Theme.foreground
                    opacity: 0.4
                    font: versionMetrics.font
                    elide: Text.ElideLeft
                }
                LucideIcon {
                    icon: "arrow-right"
                    size: 10 * root.uiScale
                    color: Theme.foreground
                    opacity: 0.4
                }
                // The part that stays dim, the part that changes bold.
                Row {
                    Text {
                        text: pkg.newV.slice(0, pkg.at)
                        color: Theme.foreground
                        opacity: 0.6
                        font: versionMetrics.font
                    }
                    Text {
                        text: pkg.newV.slice(pkg.at)
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        font.bold: true
                    }
                }
            }
        }
    }
}
