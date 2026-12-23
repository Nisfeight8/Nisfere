import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    implicitWidth: 820 * uiScale
    implicitHeight: 600 * uiScale
    
    focus: true
    anchors.fill: parent

    property string filterCategory: "all"
    property string searchQuery: ""
    property string sortKey: "memMb"
    property bool sortDescending: true

    property var displayList: []
    property var expandedGroups: ({})

    function toggleExpanded(name) {
        let copy = Object.assign({}, expandedGroups);
        copy[name] = !copy[name];
        expandedGroups = copy;
    }

    function _recomputeGroups() {
        let list = ProcessMonitorService.processes;

        if (filterCategory === "user")
            list = list.filter(p => !p.isSystem);
        else if (filterCategory === "system")
            list = list.filter(p => p.isSystem);

        if (searchQuery.trim() !== "") {
            const q = searchQuery.toLowerCase();
            list = list.filter(p => p.name.toLowerCase().includes(q));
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
            g.children.push(p);
        }

        const grouped = Object.values(groupMap);
        for (const g of grouped) {
            g.cpuPercent = Math.round(g.cpuPercent * 10) / 10;
            g.memMb = Math.round(g.memMb * 10) / 10;
            g.count = g.children.length;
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

    function _updateDisplayListLive() {
        const grouped = root._recomputeGroups();
        if (!listHoverHandler.hovered) {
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
        _updateDisplayListSorted();
    }
    Component.onDestruction: ProcessMonitorService.polling = false
    // Keys: Up/Down/Home/End/PageUp/PageDown move over the list, also
    // while typing in the search, and Enter or Space opens a group.
    // The highlight follows a name, not a place, since the list keeps
    // sorting itself; the pointer moves the same highlight.
    property string currentName: ""
    function _moveTo(index) {
        const count = displayList.length;
        if (count === 0)
            return;
        const i = Math.max(0, Math.min(count - 1, index));
        currentName = displayList[i].name;
        processListView.positionViewAtIndex(i, ListView.Contain);
    }
    Keys.onPressed: event => _handleKey(event)
    function _handleKey(event) {
        const at = displayList.findIndex(g => g.name === currentName);
        const page = Math.max(1, Math.floor(processListView.height / (42 * uiScale)));
        switch (event.key) {
        case Qt.Key_Escape:
            ShellState.closeDashboard();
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
        default:
            return;
        }
        event.accepted = true;
    }

    function sortBy(key) {
        if (root.sortKey === key)
            root.sortDescending = !root.sortDescending;
        else {
            root.sortKey = key;
            root.sortDescending = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 14 * root.uiScale

        // ── Header ──────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 16 * root.uiScale

            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 12 * root.uiScale

                Rectangle {
                    width: 44 * root.uiScale
                    height: 44 * root.uiScale
                    radius: Theme.radiusMedium * root.uiScale
                    color: Theme.cardColor
                    border.width: Theme.widgetBorderWidth
                    border.color: Theme.borderColor
                    LucideIcon {
                        anchors.centerIn: parent
                        icon: "monitor"
                        size: 22 * root.uiScale
                        color: Theme.selected
                    }
                }

                ColumnLayout {
                    spacing: 2 * root.uiScale
                    Text {
                        text: SystemInfo.osName
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontTitle * root.uiScale
                        font.bold: true
                    }
                    Text {
                        text: SystemInfo.uptime.replace(/^up /, "Up ") + " · " + root.displayList.reduce((n, g) => n + g.count, 0) + " processes"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        opacity: 0.55
                    }
                }
            }

            CircularGauge {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 80 * root.uiScale
                Layout.preferredHeight: 80 * root.uiScale
                value: SystemStatsService.cpuUsage
                mainText: Math.round(SystemStatsService.cpuUsage * 100) + "%"
                subText: "CPU"
                shape: "cookie7"
                progressColor: SystemStatsService.cpuUsage > 0.8 ? Theme.color1 : Theme.selected
                showSideText: false
            }

            CircularGauge {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 80 * root.uiScale
                Layout.preferredHeight: 80 * root.uiScale
                value: SystemStatsService.ramUsage
                mainText: SystemStatsService.ramUsedText
                subText: "Memory"
                shape: "cookie12"
                progressColor: Theme.color4
                showSideText: false
            }

            Item {
                Layout.preferredWidth: 28 * root.uiScale
            }
        }

        // ── Search + filter ─────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 10 * root.uiScale

            SearchBar {
                Layout.fillWidth: true
                placeholderText: "Search processes..."
                uiScale: root.uiScale
                text: root.searchQuery
                onTextChanged: root.searchQuery = text
                // The list's keys, from inside the search too; Home,
                // End and Space stay with the text.
                onKeyPressed: event => {
                    if ([Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown].includes(event.key))
                        root._handleKey(event);
                }
            }

            RowLayout {
                spacing: 6 * root.uiScale
                Repeater {
                    model: [
                        {
                            key: "all",
                            label: "All"
                        },
                        {
                            key: "user",
                            label: "User"
                        },
                        {
                            key: "system",
                            label: "System"
                        },
                    ]
                    NavTile {
                        implicitWidth: 74 * root.uiScale
                        icon: ""
                        label: modelData.label
                        isActive: root.filterCategory === modelData.key
                        uiScale: root.uiScale
                        onTapped: root.filterCategory = modelData.key
                    }
                }
            }

            // Refresh: how often, pause, and once by hand while paused
            RowLayout {
                spacing: 6 * root.uiScale

                NavTile {
                    implicitWidth: 66 * root.uiScale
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
        }

        // ── Table header ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            Text {
                Layout.fillWidth: true
                text: "Name"
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                opacity: 0.5
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.sortBy("name")
                }
            }
            RowLayout {
                Layout.preferredWidth: 70 * root.uiScale
                spacing: 2 * root.uiScale
                Text {
                    text: "CPU"
                    color: root.sortKey === "cpuPercent" ? Theme.selected : Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: root.sortKey === "cpuPercent" ? 1.0 : 0.5
                }
                LucideIcon {
                    visible: root.sortKey === "cpuPercent"
                    icon: root.sortDescending ? "chevron-down" : "chevron-up"
                    size: 11 * root.uiScale
                    color: Theme.selected
                }
                TapHandler {
                    onTapped: root.sortBy("cpuPercent")
                }
            }
            RowLayout {
                Layout.preferredWidth: 90 * root.uiScale
                spacing: 2 * root.uiScale
                Text {
                    text: "Memory"
                    color: root.sortKey === "memMb" ? Theme.selected : Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    font.bold: root.sortKey === "memMb"
                    opacity: root.sortKey === "memMb" ? 1.0 : 0.5
                }
                LucideIcon {
                    visible: root.sortKey === "memMb"
                    icon: root.sortDescending ? "chevron-down" : "chevron-up"
                    size: 11 * root.uiScale
                    color: Theme.selected
                }
                TapHandler {
                    onTapped: root.sortBy("memMb")
                }
            }
            Text {
                Layout.preferredWidth: 44 * root.uiScale
                text: "PID"
                color: Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontCaption * root.uiScale
                opacity: 0.5
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.sortBy("pid")
                }
            }
            Item {
                Layout.preferredWidth: 20 * root.uiScale
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.dividerColor
            opacity: 0.4
        }

        // ── Process list ─────────────────────────────────────────
        ListView {
            id: processListView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.displayList
            spacing: 2 * root.uiScale
            ScrollBar.vertical: CustomScrollBar {
                uiScale: root.uiScale
            }
            HoverHandler {
                id: listHoverHandler
            }

            delegate: Rectangle {
                id: row
                readonly property bool isHovered: rowHover.hovered || root.currentName === modelData.name
                readonly property bool isExpanded: !!root.expandedGroups[modelData.name]
                readonly property bool hasMultiple: modelData.count > 1

                width: ListView.view.width
                height: (40 * root.uiScale) + (isExpanded && hasMultiple ? modelData.count * (26 * root.uiScale) : 0)
                radius: Theme.radiusSmall * root.uiScale
                color: isHovered ? Theme.backgroundAlt : "transparent"
                clip: true
                Behavior on height {
                    Anim {
                        type: Anim.Resize
                    }
                }

                readonly property string iconName: DesktopEntryService.lookup(modelData.name)?.icon ?? ""

                ColumnLayout {
                    anchors {
                        fill: parent
                        leftMargin: 8 * root.uiScale
                        rightMargin: 8 * root.uiScale
                        topMargin: 2 * root.uiScale
                    }
                    spacing: 2 * root.uiScale

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38 * root.uiScale
                        spacing: 8 * root.uiScale

                        Item {
                            width: 20 * root.uiScale
                            height: 20 * root.uiScale
                            Image {
                                id: procIcon
                                anchors.fill: parent
                                source: row.iconName !== "" ? DesktopEntryService.resolveIconPath(row.iconName) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                visible: status === Image.Ready
                            }
                            LucideIcon {
                                anchors.centerIn: parent
                                icon: "cpu"
                                size: 14 * root.uiScale
                                color: Theme.foreground
                                opacity: 0.4
                                visible: procIcon.status !== Image.Ready
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            text: modelData.name
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.preferredWidth: 70 * root.uiScale
                            text: modelData.cpuPercent.toFixed(1) + "%"
                            color: modelData.cpuPercent > 50 ? Theme.color1 : Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.preferredWidth: 90 * root.uiScale
                            text: modelData.memMb >= 1024 ? (modelData.memMb / 1024).toFixed(1) + " GB" : modelData.memMb.toFixed(1) + " MB"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                        Text {
                            Layout.preferredWidth: 44 * root.uiScale
                            text: row.hasMultiple ? ("×" + modelData.count) : modelData.pid.toString()
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            opacity: 0.6
                        }
                        IconButton {
                            size: 20 * root.uiScale
                            iconSize: 13 * root.uiScale
                            icon: row.isExpanded ? "chevron-up" : "chevron-down"
                            // Not `visible`, which would shift the other columns
                            opacity: row.hasMultiple ? 1 : 0
                            enabled: row.hasMultiple
                            onTapped: root.toggleExpanded(modelData.name)
                        }
                    }

                    Repeater {
                        model: (row.isExpanded && row.hasMultiple) ? modelData.children : []

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24 * root.uiScale
                            Layout.leftMargin: 28 * root.uiScale
                            spacing: 8 * root.uiScale

                            Text {
                                Layout.fillWidth: true
                                text: "PID " + modelData.pid
                                color: Theme.foreground
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                                opacity: 0.6
                            }
                            Text {
                                Layout.preferredWidth: 70 * root.uiScale
                                text: modelData.cpuPercent.toFixed(1) + "%"
                                color: Theme.foreground
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                                opacity: 0.6
                            }
                            Text {
                                Layout.preferredWidth: 90 * root.uiScale
                                text: modelData.memMb.toFixed(1) + " MB"
                                color: Theme.foreground
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                                opacity: 0.6
                            }
                        }
                    }
                }

                HoverHandler {
                    id: rowHover
                    onHoveredChanged: {
                        if (hovered)
                            root.currentName = modelData.name;
                        else if (root.currentName === modelData.name)
                            root.currentName = "";
                    }
                }
            }

            EmptyState {
                anchors.centerIn: parent
                visible: root.displayList.length === 0
                uiScale: root.uiScale
                icon: "search-x"
                title: loading ? "Loading processes..." : "No matching processes"
                loading: ProcessMonitorService.processes.length === 0
                hint: "Try a different search or filter"
            }
        }
    }

    IconButton {
        anchors.top: parent.top
        anchors.right: parent.right
        icon: "x"
        size: 28 * root.uiScale
        variant: IconButton.Filled
        accent: Theme.color1
        tooltipText: "Close"
        onTapped: ShellState.closeResumableComponent()
    }
}
