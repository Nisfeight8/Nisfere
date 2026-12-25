import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import "widgets"
import "../components"

Rectangle {
    id: root

    // Was missing entirely — CustomScrollView below already read
    // `root.uiScale`, but nothing here ever declared it, so that
    // binding silently resolved to undefined and nothing in this file
    // scaled with the rest of DockerManager at all.
    property real uiScale: 1.0

    property var expandedProjects: ({})

    // Object.entries + map instead of manual var/for key iteration —
    // same data, clearer. config_files defaults to [] (an array) now,
    // not "" (a string) — the daemon always sends it as a list (see
    // docker_service.py's _fetch_containers), so the old string
    // default was the wrong type for whatever eventually consumes it.
    readonly property var projectsArray: Object.entries(DockerService.composeProjects ?? {}).map(([name, p]) => ({
                name: name,
                working_dir: p.working_dir ?? "",
                config_files: p.config_files ?? [],
                containers: p.containers ?? []
            }))

    // What the list shows: the search (container name, service, image or
    // project name; a project's name keeps all its containers) and the
    // running-only filter. Projects with something running come first.
    property string filterText: ""
    property bool runningOnly: false
    function _keep(c, projectName) {
        if (runningOnly && c.status !== "running")
            return false;
        const q = filterText.trim().toLowerCase();
        if (q === "")
            return true;
        return [c.name, c.service, c.image, projectName].some(v => (v ?? "").toLowerCase().includes(q));
    }
    readonly property var shownProjects: projectsArray.map(p => Object.assign({}, p, {
                containers: p.containers.filter(c => _keep(c, p.name))
            })).filter(p => p.containers.length > 0).sort((a, b) => {
            const ra = a.containers.some(c => c.status === "running") ? 0 : 1;
            const rb = b.containers.some(c => c.status === "running") ? 0 : 1;
            return ra - rb || a.name.localeCompare(b.name);
        })
    readonly property var shownStandalone: (DockerService.standaloneContainers ?? []).filter(c => _keep(c, "")).sort((a, b) => (a.status === "running" ? 0 : 1) - (b.status === "running" ? 0 : 1) || a.name.localeCompare(b.name))
    readonly property bool _filtered: runningOnly || filterText.trim() !== ""

    function focusSearch() {
        searchBar.input.forceActiveFocus();
    }
    // Esc: clears the search first; true when there was something to clear.
    function clearFilter() {
        if (filterText === "" && !searchBar.input.activeFocus)
            return false;
        searchBar.text = "";
        root.forceActiveFocus();
        return true;
    }

    function isExpanded(name) {
        return expandedProjects.hasOwnProperty(name) ? expandedProjects[name] : true;
    }
    function toggleExpanded(name) {
        const copy = Object.assign({}, expandedProjects);
        copy[name] = !isExpanded(name);
        expandedProjects = copy;
    }

    // The highlighted container, by id so it stays on the same one when
    // the list refreshes; "" lights nothing. Keys and the pointer share it.
    property string currentId: ""
    // Every container shown, in screen order: open projects, then the
    // standalone ones.
    readonly property var _shown: {
        const out = [];
        for (const p of shownProjects)
            if (isExpanded(p.name))
                for (const c of p.containers)
                    out.push(c);
        for (const c of shownStandalone)
            out.push(c);
        return out;
    }
    function handleKey(event) {
        const ids = _shown.map(c => c.id);
        if (ids.length === 0)
            return false;
        const at = ids.indexOf(currentId);
        let next;
        switch (event.key) {
        case Qt.Key_Up:
            next = at < 0 ? ids.length - 1 : Math.max(0, at - 1);
            break;
        case Qt.Key_Down:
            next = at < 0 ? 0 : Math.min(ids.length - 1, at + 1);
            break;
        case Qt.Key_Home:
            next = 0;
            break;
        case Qt.Key_End:
            next = ids.length - 1;
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (at >= 0)
                DockerService.requestAndNavigate(currentId);
            return true;
        default:
            return false;
        }
        currentId = ids[next];
        _reveal(currentId);
        return true;
    }
    // Scrolls the list so the highlighted row is in view.
    function _reveal(id) {
        const row = _rowsById[id];
        if (!row)
            return;
        const y = row.mapToItem(list.contentItem, 0, 0).y;
        if (y < list.contentY)
            list.contentY = y;
        else if (y + row.height > list.contentY + list.height)
            list.contentY = y + row.height - list.height;
    }
    // Rows register themselves here, so _reveal can find them.
    property var _rowsById: ({})

    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        spacing: 6 * root.uiScale

        // 1. Header
        Rectangle {
            Layout.fillWidth: true
            border.color: Theme.borderColor
            border.width: Theme.widgetBorderWidth
            color: Theme.cardColor
            height: 54 * root.uiScale
            radius: Math.max(0, Theme.radius - 2)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14 * root.uiScale
                anchors.rightMargin: 12 * root.uiScale
                spacing: 10 * root.uiScale

                LucideIcon {
                    icon: "container"
                    size: 22 * root.uiScale
                    color: Theme.selected
                }
                Column {
                    spacing: 1 * root.uiScale

                    Text {
                        color: Theme.foreground
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontTitle * root.uiScale
                        text: "Docker"
                    }
                    Text {
                        color: Theme.foregroundAlt
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: root.projectsArray.length + " projects · " + DockerService.standaloneContainers.length + " standalone"
                    }
                }
                Item {
                    Layout.fillWidth: true
                }

                SearchBar {
                    id: searchBar
                    Layout.preferredWidth: 240 * root.uiScale
                    height: 34 * root.uiScale
                    uiScale: root.uiScale
                    placeholderText: "Filter containers"
                    onTextChanged: root.filterText = text
                }

                // Running / total badge; a click shows only what runs.
                Rectangle {
                    id: badge

                    property color bc: hasError ? Theme.color1 : DockerService.runningContainers > 0 ? Theme.color10 : Theme.foregroundAlt
                    property bool hasError: DockerService.errorMessage !== ""

                    border.color: Qt.rgba(bc.r, bc.g, bc.b, root.runningOnly ? 0.9 : 0.45)
                    border.width: root.runningOnly ? 2 : 1
                    color: Qt.rgba(bc.r, bc.g, bc.b, root.runningOnly ? 0.25 : badgeHover.hovered ? 0.2 : 0.12)
                    height: 28 * root.uiScale
                    radius: height / 2
                    width: badgeText.implicitWidth + 18 * root.uiScale

                    Text {
                        id: badgeText

                        anchors.centerIn: parent
                        color: badge.bc
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: badge.hasError ? "Error" : DockerService.runningContainers + "/" + DockerService.totalContainers + " running"
                    }
                    HoverHandler {
                        id: badgeHover
                        enabled: !badge.hasError
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        enabled: !badge.hasError
                        onTapped: root.runningOnly = !root.runningOnly
                    }
                    StyledToolTip {
                        visible: badgeHover.hovered
                        text: root.runningOnly ? "Show every container" : "Show only running containers"
                    }
                }
            }
        }

        ErrorBanner {
            uiScale: root.uiScale
        }

        EmptyState {
            Layout.fillHeight: true
            Layout.fillWidth: true
            visible: !list.hasItems
            uiScale: root.uiScale
            readonly property bool _noMatch: root._filtered && (root.projectsArray.length > 0 || DockerService.standaloneContainers.length > 0)
            icon: DockerService.errorMessage !== "" ? "unplug" : _noMatch ? "search" : "container"
            title: DockerService.loading ? "Loading..." : (DockerService.errorMessage !== "" ? "Docker isn't available" : _noMatch ? "No matching containers" : "No containers")
            hint: DockerService.errorMessage !== "" ? "Check that the Docker service is running" : _noMatch ? (root.runningOnly ? "Only running ones are shown: click the badge for all" : "Try another name, service or image") : "Containers you create show up here"
            loading: DockerService.loading
        }

        CustomScrollView {
            id: list
            readonly property bool hasItems: root.shownProjects.length > 0 || root.shownStandalone.length > 0
            visible: hasItems
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            uiScale: root.uiScale

            Column {
                spacing: 6 * root.uiScale
                width: parent.width

                Repeater {
                    model: root.shownProjects

                    delegate: ProjectSection {
                        required property var modelData
                        uiScale: root.uiScale
                        listPage: root
                        isExpanded: root.isExpanded(proj.name)
                        proj: modelData

                        onToggleRequested: root.toggleExpanded(proj.name)
                    }
                }
                StandaloneSection {
                    uiScale: root.uiScale
                    listPage: root
                    containers: root.shownStandalone
                }
            }
        }
    }
}
