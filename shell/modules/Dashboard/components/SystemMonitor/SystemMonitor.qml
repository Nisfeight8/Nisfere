import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services
import "../DockerManager/components"
import "../GitManager/components"

// The system at a glance (CPU and memory with their history, swap,
// temperature, processes) and its processes, grouped by program, with End
// and Force kill for the user's own. The list keeps its order while the
// pointer is over it, so a row doesn't move away from under a click.
Item {
    id: root

    property real uiScale: 1.0

    implicitWidth: 880 * uiScale
    implicitHeight: 640 * uiScale
    anchors.fill: parent
    focus: true

    property string filterCategory: "all"
    property string searchQuery: ""
    property string sortKey: "memMb"
    property bool sortDescending: true

    property var displayList: []
    property var expandedGroups: ({})
    readonly property bool _anyOpen: dialog.isOpen || menu.isOpen
    readonly property real _maxMemMb: displayList.reduce((m, g) => Math.max(m, g.memMb), 1)

    function toggleExpanded(name) {
        const copy = Object.assign({}, expandedGroups);
        copy[name] = !copy[name];
        expandedGroups = copy;
    }

    // ── The list: filtered, grouped by name, sorted ───────────────────────
    function _recomputeGroups() {
        let list = ProcessMonitorService.processes;
        if (filterCategory === "user")
            list = list.filter(p => !p.isSystem);
        else if (filterCategory === "system")
            list = list.filter(p => p.isSystem);
        if (searchQuery.trim() !== "") {
            const q = searchQuery.trim().toLowerCase();
            list = list.filter(p => p.name.toLowerCase().includes(q) || String(p.pid) === q || (p.cmd ?? "").toLowerCase().includes(q));
        }

        const groupMap = {};
        for (const p of list) {
            let g = groupMap[p.name];
            if (!g) {
                g = {
                    name: p.name,
                    cpuPercent: 0,
                    memMb: 0,
                    isSystem: p.isSystem,
                    pid: p.pid,
                    children: []
                };
                groupMap[p.name] = g;
            }
            g.cpuPercent += p.cpuPercent;
            g.memMb += p.memMb;
            g.pid = Math.min(g.pid, p.pid);
            g.children.push(p);
        }
        const grouped = Object.values(groupMap);
        for (const g of grouped) {
            g.cpuPercent = Math.round(g.cpuPercent * 10) / 10;
            g.memMb = Math.round(g.memMb * 10) / 10;
            g.count = g.children.length;
            g.children.sort((a, b) => b.memMb - a.memMb);
        }
        return grouped;
    }
    function _sortGroups(grouped) {
        grouped.sort((a, b) => {
            let av = a[root.sortKey], bv = b[root.sortKey];
            if (typeof av === "string") {
                av = av.toLowerCase();
                bv = bv.toLowerCase();
            }
            if (av < bv)
                return root.sortDescending ? 1 : -1;
            if (av > bv)
                return root.sortDescending ? -1 : 1;
            return 0;
        });
        return grouped;
    }
    function _updateDisplayListSorted() {
        displayList = _sortGroups(_recomputeGroups());
    }
    // While the pointer is on the list the rows keep their places; new
    // ones go to the end.
    function _updateDisplayListLive() {
        const grouped = root._recomputeGroups();
        if (!listHover.hovered) {
            displayList = root._sortGroups(grouped);
            return;
        }
        const byName = new Map(grouped.map(g => [g.name, g]));
        const ordered = [];
        for (const prev of root.displayList) {
            if (byName.has(prev.name)) {
                ordered.push(byName.get(prev.name));
                byName.delete(prev.name);
            }
        }
        for (const g of byName.values())
            ordered.push(g);
        displayList = ordered;
    }

    onSearchQueryChanged: _updateDisplayListSorted()
    onFilterCategoryChanged: _updateDisplayListSorted()
    onSortKeyChanged: _updateDisplayListSorted()
    onSortDescendingChanged: _updateDisplayListSorted()
    Connections {
        target: ProcessMonitorService
        function onProcessesChanged() {
            root._updateDisplayListLive();
        }
    }
    Component.onCompleted: {
        ProcessMonitorService.polling = true;
        ProcessMonitorService.dismissEndMessage();
        _updateDisplayListSorted();
    }
    Component.onDestruction: ProcessMonitorService.polling = false

    function sortBy(key) {
        if (root.sortKey === key)
            root.sortDescending = !root.sortDescending;
        else {
            root.sortKey = key;
            // Names read best from A, figures from the largest.
            root.sortDescending = key !== "name";
        }
    }

    // ── Ending processes ──────────────────────────────────────────────────
    // Plain data in ({name, targets, count, pid, cmd}): rows are rebuilt by
    // every refresh.
    function runOp(op, arg, anchor) {
        switch (op) {
        case "end":
            if (arg.count > 0)
                dialog.ask("End " + arg.name + "?", arg.count === 1 ? "It's asked to close, as when you quit it: unsaved work may be lost." : "Its " + arg.count + " processes are asked to close, as when you quit it: unsaved work may be lost.", "End", "endNow", arg);
            break;
        case "kill":
            if (arg.count > 0)
                dialog.ask("Force kill " + arg.name + "?", (arg.count === 1 ? "It stops at once" : "Its " + arg.count + " processes stop at once") + ", without a chance to save anything.", "Force kill", "killNow", arg);
            break;
        case "endNow":
            ProcessMonitorService.end(arg.name, arg.targets, false);
            break;
        case "killNow":
            ProcessMonitorService.end(arg.name, arg.targets, true);
            break;
        case "menu":
            root._menuArg = arg;
            menu.open(anchor);
            break;
        case "copy":
            Quickshell.execDetached(["wl-copy", "--", String(arg)]);
            break;
        }
    }
    property var _menuArg: null

    // ── Keys ──────────────────────────────────────────────────────────────
    // Up/Down/Home/End/PageUp/PageDown move over the list, also while typing
    // in the search; Enter or Space opens a group; Delete ends it,
    // Shift+Delete force kills it; Ctrl+F searches; Esc steps back. The
    // highlight follows a name, not a place, since the list sorts itself.
    property string currentName: ""
    function _moveTo(index) {
        const count = displayList.length;
        if (count === 0)
            return;
        const i = Math.max(0, Math.min(count - 1, index));
        currentName = displayList[i].name;
        processList.positionViewAtIndex(i, ListView.Contain);
    }
    function _currentTarget() {
        const g = displayList.find(x => x.name === currentName);
        if (!g)
            return null;
        const list = g.children.filter(p => !p.isSystem && !p.protected);
        return {
            name: g.name,
            targets: list.map(p => ({
                        pid: p.pid,
                        start: p.start
                    })),
            count: list.length
        };
    }
    Keys.onPressed: event => _handleKey(event)
    function _handleKey(event) {
        if (dialog.isOpen) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                dialog.confirm();
            else if (event.key === Qt.Key_Escape)
                dialog.cancel();
            event.accepted = true;
            return;
        }
        if (menu.isOpen) {
            if (event.key === Qt.Key_Escape)
                menu.close();
            event.accepted = true;
            return;
        }
        const at = displayList.findIndex(g => g.name === currentName);
        const page = Math.max(1, Math.floor(processList.height / (42 * uiScale)));
        switch (event.key) {
        case Qt.Key_Escape:
            if (root.searchQuery !== "")
                searchBar.text = "";
            else
                ShellState.closeDashboard();
            break;
        case Qt.Key_F:
            if (!(event.modifiers & Qt.ControlModifier))
                return;
            searchBar.input.forceActiveFocus();
            break;
        case Qt.Key_Up:
            _moveTo(at < 0 ? displayList.length - 1 : at - 1);
            break;
        case Qt.Key_Down:
            _moveTo(at + 1);
            break;
        case Qt.Key_PageUp:
            _moveTo(at - page);
            break;
        case Qt.Key_PageDown:
            _moveTo(at < 0 ? page - 1 : at + page);
            break;
        case Qt.Key_Home:
            _moveTo(0);
            break;
        case Qt.Key_End:
            _moveTo(displayList.length - 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (at >= 0 && displayList[at].count > 1)
                toggleExpanded(currentName);
            break;
        case Qt.Key_Delete:
            {
                const t = _currentTarget();
                if (t)
                    runOp(event.modifiers & Qt.ShiftModifier ? "kill" : "end", t);
                break;
            }
        default:
            return;
        }
        event.accepted = true;
    }

    ColumnLayout {
        anchors.fill: parent
        // Off while the dialog or the menu is open: a handler under them
        // would otherwise take the same click.
        enabled: !root._anyOpen
        spacing: 10 * root.uiScale

        // ── Title and close ─────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            Rectangle {
                id: titleCard
                Layout.fillWidth: true
                Layout.preferredHeight: 48 * root.uiScale
                radius: Theme.radius
                color: Theme.cardColor
                border.width: Theme.widgetBorderWidth
                border.color: Theme.borderColor

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10 * root.uiScale
                    anchors.rightMargin: 12 * root.uiScale
                    spacing: 10 * root.uiScale

                    Rectangle {
                        Layout.preferredWidth: 30 * root.uiScale
                        Layout.preferredHeight: 30 * root.uiScale
                        radius: Theme.style.pillButtons ? width / 2 : Theme.radiusSmall
                        color: Qt.rgba(Theme.selected.r, Theme.selected.g, Theme.selected.b, 0.16)
                        LucideIcon {
                            anchors.centerIn: parent
                            icon: "activity"
                            size: 16 * root.uiScale
                            color: Theme.selected
                        }
                    }
                    Text {
                        color: Theme.foreground
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontTitle * root.uiScale
                        text: "System Monitor"
                    }
                    Text {
                        Layout.fillWidth: true
                        color: Theme.foregroundAlt
                        elide: Text.ElideRight
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: SystemInfo.osName + " · " + SystemInfo.uptime.replace(/^up /, "up ")
                    }
                }
            }
            IconButton {
                icon: "x"
                size: titleCard.height
                variant: IconButton.Filled
                accent: Theme.color1
                tooltipText: "Close"
                onTapped: ShellState.closeResumableComponent()
            }
        }

        // ── The figures ─────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            StatCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                uiScale: root.uiScale
                icon: "cpu"
                value: Math.round(SystemStatsService.cpuUsage * 100) + "%"
                label: "CPU"
                tone: SystemStatsService.cpuUsage > 0.8 ? Theme.color1 : Theme.selected
                history: SystemStatsService.cpuHistory
                clickable: true
                active: root.sortKey === "cpuPercent"
                tooltipText: "Sort by CPU"
                onTapped: root.sortBy("cpuPercent")
            }
            StatCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                uiScale: root.uiScale
                icon: "memory-stick"
                value: SystemStatsService.ramUsedText
                label: "Memory of " + SystemStatsService.ramTotalText
                tone: SystemStatsService.ramUsage > 0.9 ? Theme.color1 : Theme.color4
                history: SystemStatsService.ramHistory
                clickable: true
                active: root.sortKey === "memMb"
                tooltipText: "Sort by memory"
                onTapped: root.sortBy("memMb")
            }
            StatCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                uiScale: root.uiScale
                readonly property int used: ProcessMonitorService.swapUsedMb
                readonly property int total: ProcessMonitorService.swapTotalMb
                icon: "arrow-right-left"
                value: total === 0 ? "None" : used >= 1024 ? (used / 1024).toFixed(1) + " GB" : used + " MB"
                label: total === 0 ? "Swap" : "Swap of " + (total / 1024).toFixed(total >= 10240 ? 0 : 1) + " GB"
                tone: total > 0 && used / total > 0.5 ? Theme.color3 : Theme.color11
            }
            StatCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                uiScale: root.uiScale
                readonly property int celsius: parseInt(SystemStatsService.cpuTempText) || 0
                icon: "thermometer"
                value: celsius > 0 ? celsius + "°C" : "N/A"
                label: "CPU temperature"
                tone: celsius >= 85 ? Theme.color1 : celsius >= 70 ? Theme.color3 : Theme.color10
            }
            StatCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                uiScale: root.uiScale
                icon: "list-tree"
                value: String(ProcessMonitorService.processes.length)
                label: root.displayList.length + " programs"
                tone: Theme.color6
            }
        }

        // ── Search, filter, refresh ─────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            SearchBar {
                id: searchBar
                Layout.fillWidth: true
                placeholderText: "Search by name, command or PID…"
                uiScale: root.uiScale
                text: root.searchQuery
                onTextChanged: root.searchQuery = text
                // The list's keys, from inside the search too; Home, End
                // and Space stay with the text.
                onKeyPressed: event => {
                    if ([Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown].includes(event.key))
                        root._handleKey(event);
                    else if (event.key === Qt.Key_Escape) {
                        if (searchBar.text !== "")
                            searchBar.text = "";
                        root.forceActiveFocus();
                        event.accepted = true;
                    }
                }
            }
            Repeater {
                model: [
                    {
                        key: "all",
                        label: "All"
                    },
                    {
                        key: "user",
                        label: "Mine"
                    },
                    {
                        key: "system",
                        label: "System"
                    }
                ]
                NavTile {
                    required property var modelData
                    implicitWidth: 72 * root.uiScale
                    label: modelData.label
                    isActive: root.filterCategory === modelData.key
                    uiScale: root.uiScale
                    onTapped: root.filterCategory = modelData.key
                }
            }
            NavTile {
                implicitWidth: 64 * root.uiScale
                icon: "timer"
                label: ProcessMonitorService.intervalSeconds + "s"
                uiScale: root.uiScale
                tooltipText: "Refreshes every " + ProcessMonitorService.intervalSeconds + "s, click to change"
                opacity: ProcessMonitorService.paused ? 0.5 : 1.0
                onTapped: ProcessMonitorService.cycleInterval()
            }
            IconButton {
                icon: ProcessMonitorService.paused ? "play" : "pause"
                size: 36 * root.uiScale
                iconSize: 15 * root.uiScale
                variant: IconButton.Filled
                isActive: ProcessMonitorService.paused
                tooltipText: ProcessMonitorService.paused ? "Resume auto refresh" : "Pause auto refresh"
                onTapped: ProcessMonitorService.paused = !ProcessMonitorService.paused
            }
            IconButton {
                icon: "refresh-cw"
                size: 36 * root.uiScale
                iconSize: 15 * root.uiScale
                variant: IconButton.Filled
                tooltipText: "Refresh now"
                onTapped: ProcessMonitorService.refresh()
            }
        }

        // ── What an end left behind ─────────────────────────────────────
        Rectangle {
            id: endBanner
            readonly property var survivors: ProcessMonitorService.survivors
            readonly property var error: ProcessMonitorService.endError
            readonly property color tone: error ? Theme.color1 : Theme.color3
            Layout.fillWidth: true
            visible: !!survivors || !!error
            implicitHeight: 40 * root.uiScale
            radius: Theme.radiusMedium
            color: Qt.rgba(tone.r, tone.g, tone.b, 0.12)
            border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
            border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.40)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12 * root.uiScale
                anchors.rightMargin: 6 * root.uiScale
                spacing: 8 * root.uiScale

                LucideIcon {
                    icon: "triangle-alert"
                    size: 13 * root.uiScale
                    color: endBanner.tone
                }
                Text {
                    Layout.fillWidth: true
                    color: endBanner.tone
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    text: {
                        if (endBanner.error)
                            return endBanner.error.name + ": " + endBanner.error.message;
                        if (!endBanner.survivors)
                            return "";
                        const n = endBanner.survivors.targets.length;
                        return endBanner.survivors.name + (n === 1 ? " is still running" : " is still running (" + n + " processes)") + (endBanner.survivors.force ? "" : ": it didn't close when asked");
                    }
                }
                TextButton {
                    visible: !!endBanner.survivors
                    uiScale: root.uiScale
                    icon: "skull"
                    label: "Force kill"
                    tone: Theme.color1
                    primary: true
                    loading: ProcessMonitorService.ending !== ""
                    onTapped: {
                        const s = endBanner.survivors;
                        ProcessMonitorService.end(s.name, s.targets, true);
                    }
                }
                IconButton {
                    icon: "x"
                    size: 22 * root.uiScale
                    iconColor: endBanner.tone
                    tooltipText: "Dismiss"
                    onTapped: ProcessMonitorService.dismissEndMessage()
                }
            }
        }

        // ── The processes ───────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.radius
            color: Theme.cardColor
            border.width: Theme.widgetBorderWidth
            border.color: Theme.borderColor
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6 * root.uiScale
                spacing: 2 * root.uiScale

                // Column titles, each sorting by itself. Same widths as the
                // rows (ProcessRow).
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28 * root.uiScale
                    Layout.fillHeight: false
                    Layout.leftMargin: 36 * root.uiScale
                    Layout.rightMargin: 14 * root.uiScale
                    spacing: 8 * root.uiScale

                    Repeater {
                        model: [
                            {
                                key: "name",
                                title: "Name",
                                width: -1
                            },
                            {
                                key: "cpuPercent",
                                title: "CPU",
                                width: 64
                            },
                            {
                                key: "memMb",
                                title: "Memory",
                                width: 140
                            },
                            {
                                key: "pid",
                                title: "PID",
                                width: 56
                            }
                        ]
                        delegate: Item {
                            id: column
                            required property var modelData
                            readonly property bool sorted: root.sortKey === modelData.key
                            Layout.fillWidth: modelData.width < 0
                            Layout.preferredWidth: modelData.width < 0 ? 0 : modelData.width * root.uiScale
                            // A fixed height, not fillHeight: that would make
                            // the whole title row stretch against the list.
                            Layout.preferredHeight: 28 * root.uiScale

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: column.modelData.width < 0 ? undefined : parent.right
                                spacing: 3 * root.uiScale
                                Text {
                                    color: column.sorted ? Theme.selected : Theme.foregroundAlt
                                    font.bold: column.sorted
                                    font.letterSpacing: 0.6
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontCaption * 0.85 * root.uiScale
                                    text: column.modelData.title.toUpperCase()
                                }
                                LucideIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: column.sorted
                                    icon: root.sortDescending ? "chevron-down" : "chevron-up"
                                    size: 11 * root.uiScale
                                    color: Theme.selected
                                }
                            }
                            HoverHandler {
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                onTapped: root.sortBy(column.modelData.key)
                            }
                        }
                    }
                    Item {
                        Layout.preferredWidth: 84 * root.uiScale
                    }
                }

                ListView {
                    id: processList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.displayList
                    spacing: 2 * root.uiScale
                    ScrollBar.vertical: CustomScrollBar {
                        uiScale: root.uiScale
                    }
                    HoverHandler {
                        id: listHover
                    }

                    delegate: ProcessRow {
                        id: row
                        required property var modelData
                        width: processList.width - 10 * root.uiScale
                        uiScale: root.uiScale
                        group: modelData
                        maxMemMb: root._maxMemMb
                        expanded: !!root.expandedGroups[modelData.name]
                        current: root.currentName === modelData.name
                        ending: ProcessMonitorService.ending === modelData.name
                        onToggled: root.toggleExpanded(modelData.name)
                        onPointed: inside => {
                            if (inside)
                                root.currentName = row.modelData.name;
                            else if (root.currentName === row.modelData.name)
                                root.currentName = "";
                        }
                        onOp: (op, arg, anchor) => root.runOp(op, arg, anchor)
                    }

                    EmptyState {
                        anchors.centerIn: parent
                        width: parent.width
                        visible: root.displayList.length === 0
                        uiScale: root.uiScale
                        loading: ProcessMonitorService.processes.length === 0
                        icon: "search-x"
                        title: loading ? "Reading the processes…" : "No matching processes"
                        hint: loading ? "" : "Try another search or filter"
                    }
                }
            }
        }
    }

    // ── ⋯ menu and the dialog ─────────────────────────────────────────────
    GitPopup {
        id: menu
        uiScale: root.uiScale
        alignRight: true
        boxWidth: 220 * root.uiScale

        Column {
            width: menu.innerWidth

            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "skull"
                label: (root._menuArg?.count ?? 0) > 1 ? "Force kill all " + root._menuArg.count : "Force kill"
                danger: true
                enabled: (root._menuArg?.count ?? 0) > 0
                onTapped: {
                    menu.close();
                    root.runOp("kill", root._menuArg);
                }
            }
            MenuEntry {
                width: parent.width
                visible: (root._menuArg?.pid ?? 0) > 0
                uiScale: root.uiScale
                icon: "hash"
                label: "Copy the PID"
                note: String(root._menuArg?.pid ?? "")
                onTapped: {
                    menu.close();
                    root.runOp("copy", root._menuArg.pid);
                }
            }
            MenuEntry {
                width: parent.width
                visible: (root._menuArg?.cmd ?? "") !== ""
                uiScale: root.uiScale
                icon: "terminal"
                label: "Copy the command"
                onTapped: {
                    menu.close();
                    root.runOp("copy", root._menuArg.cmd);
                }
            }
            MenuEntry {
                width: parent.width
                uiScale: root.uiScale
                icon: "copy"
                label: "Copy the name"
                onTapped: {
                    menu.close();
                    root.runOp("copy", root._menuArg.name);
                }
            }
        }
    }

    GitDialog {
        id: dialog
        uiScale: root.uiScale
        onConfirmed: (op, arg) => root.runOp(op, arg)
    }
}
