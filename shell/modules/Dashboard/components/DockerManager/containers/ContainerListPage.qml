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
                stacks: p.stacks ?? [],
                containers: p.containers ?? []
            }))

    // What the list shows: the search (container name, service, image or
    // project name; a project's name keeps all its containers) and the
    // running-only filter. Projects with something running come first.
    property string filterText: ""
    // "", "running", "stopped" or "unhealthy": the summary card picked.
    property string stateFilter: ""
    function _keep(c, projectName) {
        if (stateFilter === "running" && c.status !== "running")
            return false;
        if (stateFilter === "stopped" && c.status === "running")
            return false;
        if (stateFilter === "unhealthy" && c.health !== "unhealthy")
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
    readonly property bool _filtered: stateFilter !== "" || filterText.trim() !== ""
    function _toggleState(state) {
        stateFilter = stateFilter === state ? "" : state;
    }

    // The summary's figures.
    readonly property var _all: {
        let out = (DockerService.standaloneContainers ?? []).slice();
        for (const p of projectsArray)
            out = out.concat(p.containers);
        return out;
    }
    readonly property int _unhealthy: _all.filter(c => c.health === "unhealthy").length
    readonly property string _imagesSize: {
        const seen = {};
        let bytes = 0;
        for (const i of DockerService.dockerImages)
            if (!seen[i.id]) {
                seen[i.id] = true;
                bytes += i.sizeBytes ?? 0;
            }
        return bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " GB" : Math.round(bytes / 1e6) + " MB";
    }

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

    // A project's containers as its card shows them: stack by stack when
    // it has several compose files, else as they come.
    function orderedContainers(p) {
        if ((p.stacks ?? []).length < 2)
            return p.containers;
        const out = [];
        for (const st of p.stacks)
            for (const c of p.containers)
                if (c.configFiles === st.key)
                    out.push(c);
        return out;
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
                for (const c of orderedContainers(p))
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

        // 1. Summary: each card filters the list or opens its tab.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            StatCard {
                Layout.fillWidth: true
                uiScale: root.uiScale
                icon: "play"
                tone: Theme.color10
                value: DockerService.runningContainers
                label: "Running"
                active: root.stateFilter === "running"
                tooltipText: active ? "Show every container" : "Show only running containers"
                onTapped: root._toggleState("running")
            }
            StatCard {
                Layout.fillWidth: true
                uiScale: root.uiScale
                icon: "square"
                tone: Theme.foregroundAlt
                value: Math.max(0, DockerService.totalContainers - DockerService.runningContainers)
                label: "Stopped"
                active: root.stateFilter === "stopped"
                tooltipText: active ? "Show every container" : "Show only stopped containers"
                onTapped: root._toggleState("stopped")
            }
            StatCard {
                Layout.fillWidth: true
                uiScale: root.uiScale
                icon: "heart-pulse"
                tone: root._unhealthy > 0 ? Theme.color1 : Theme.color6
                value: root._unhealthy
                label: "Unhealthy"
                active: root.stateFilter === "unhealthy"
                tooltipText: active ? "Show every container" : "Show only unhealthy containers"
                onTapped: root._toggleState("unhealthy")
            }
            StatCard {
                Layout.fillWidth: true
                uiScale: root.uiScale
                icon: "layers"
                tone: Theme.color4
                value: DockerService.dockerImages.length > 0 ? root._imagesSize : "—"
                label: "Images"
                tooltipText: "Open Images"
                onTapped: DockerService.tabRequested(1)
            }
            StatCard {
                Layout.fillWidth: true
                uiScale: root.uiScale
                icon: "database"
                tone: Theme.color5
                value: DockerService.dockerVolumes.length
                label: "Volumes"
                tooltipText: "Open Volumes"
                onTapped: DockerService.tabRequested(2)
            }
        }

        SearchBar {
            id: searchBar
            Layout.fillWidth: true
            height: 36 * root.uiScale
            uiScale: root.uiScale
            placeholderText: "Filter by name, service, image or project  ·  Ctrl+F"
            onTextChanged: root.filterText = text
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
            hint: DockerService.errorMessage !== "" ? "Check that the Docker service is running" : _noMatch ? (root.stateFilter !== "" ? "Only " + root.stateFilter + " ones are shown: click the card again for all" : "Try another name, service or image") : "Containers you create show up here"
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
                spacing: 8 * root.uiScale
                width: parent.width

                // Kept in step by name, so a poll updates the cards instead
                // of building them all again (see KeyedModel).
                KeyedModel {
                    id: projectRows
                    items: root.shownProjects
                    keyField: "name"
                }
                Repeater {
                    model: projectRows

                    delegate: ProjectSection {
                        required property string key
                        uiScale: root.uiScale
                        listPage: root
                        isExpanded: root.isExpanded(key)
                        proj: projectRows.byKey[key] ?? ({})

                        onToggleRequested: root.toggleExpanded(key)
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
