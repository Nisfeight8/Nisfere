import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root

    property real uiScale: 1.0
    required property string repoPath

    // Bottom-up from actual content, NOT a fixed height — a git
    // manager showing "working tree clean" (nothing else, tiny) and
    // one showing 50 changed files are legitimately very different
    // sizes, unlike Docker/Settings/SysMon (persistent, roughly-
    // constant-sized content). A hard floor still applies so it
    // doesn't feel cramped when empty; the file-list area itself is
    // separately capped (see _maxFileListHeight below) so a huge
    // change set scrolls internally instead of growing the whole
    // panel unboundedly.
    readonly property real _minHeight: 380
    readonly property real _maxFileListHeight: 340

    implicitWidth: 720 * uiScale
    implicitHeight: Math.max(_minHeight * uiScale, mainColumn.implicitHeight + 32 * uiScale)

    anchors.fill: parent
    focus: true
    readonly property string repoName: {
        const parts = repoPath.split("/").filter(p => p !== "");
        return parts.length > 0 ? parts[parts.length - 1] : repoPath;
    }
    readonly property var status: GitService.statusFor(repoPath)
    readonly property var currentError: GitService.errorFor(repoPath)

    readonly property bool _busy: GitService.isRepoBusy(repoPath)
    // No upstream yet: Push becomes Publish, which sets one.
    readonly property bool _unpublished: !!status && !status.upstream && !status.unborn && (status.remotes ?? []).length > 0
    readonly property bool _noRemote: !!status && (status.remotes ?? []).length === 0

    function _open() {
        GitService.requestStatus(repoPath);
        // Behind counts are only as fresh as the last fetch.
        GitService.fetch(repoPath, true);
        const draft = GitService.draftFor(repoPath);
        commitMessageField.text = draft.summary;
    }
    Component.onCompleted: _open()
    onRepoPathChanged: _open()

    // Files change outside the panel (the editor, a terminal): read the
    // status again while it is open, and fetch now and then.
    Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: {
            if (!root._busy)
                GitService.requestStatus(root.repoPath);
        }
    }
    Timer {
        interval: 5 * 60 * 1000
        running: true
        repeat: true
        onTriggered: GitService.fetch(root.repoPath, true)
    }
    function _fetchedText() {
        const at = root.status?.fetchedAt ?? 0;
        if (!at)
            return "never fetched";
        const minutes = Math.floor((Date.now() / 1000 - at) / 60);
        if (minutes < 1)
            return "fetched just now";
        if (minutes < 60)
            return "fetched " + minutes + " min ago";
        const hours = Math.floor(minutes / 60);
        return hours < 24 ? "fetched " + hours + " h ago" : "fetched " + Math.floor(hours / 24) + " d ago";
    }
    function _pushOrPublish() {
        if (root._unpublished)
            GitService.publish(root.repoPath);
        else
            GitService.push(root.repoPath);
    }
    // Keys: Up/Down/Home/End move over every file, through all the
    // sections, and Enter or Space runs the file's action (stage,
    // unstage, resolve). Enter in the commit message commits. The
    // pointer moves the same highlight.
    readonly property var _sections: [conflictsSection, stagedSection, changesSection, untrackedSection]
    // Every file shown, in screen order, as { section, file }.
    readonly property var _rows: {
        const out = [];
        for (const sec of _sections)
            for (const f of sec.files)
                out.push({
                    section: sec,
                    file: f
                });
        return out;
    }
    property var currentSection: null
    property string currentFile: ""
    // Where the keys left the highlight: when its file moves to another
    // section (staged, unstaged), the highlight stays at that place, so
    // the next file is ready for the next key.
    property int _keyIndex: -1
    on_RowsChanged: {
        if (_keyIndex < 0 || _rows.some(r => r.section === currentSection && r.file === currentFile))
            return;
        if (_rows.length === 0) {
            currentSection = null;
            currentFile = "";
        } else
            _moveTo(_keyIndex);
    }
    function _moveTo(index) {
        if (_rows.length === 0)
            return;
        _keyIndex = Math.max(0, Math.min(_rows.length - 1, index));
        const row = _rows[_keyIndex];
        currentSection = row.section;
        currentFile = row.file;
        // Scroll so the row is in view.
        const item = row.section.rowFor(row.file);
        if (!item)
            return;
        const y = item.mapToItem(filesScroll.contentItem, 0, 0).y;
        if (y < filesScroll.contentY)
            filesScroll.contentY = y;
        else if (y + item.height > filesScroll.contentY + filesScroll.height)
            filesScroll.contentY = y + item.height - filesScroll.height;
    }
    Keys.onPressed: event => _handleKey(event)
    function _handleKey(event) {
        const at = _rows.findIndex(r => r.section === currentSection && r.file === currentFile);
        switch (event.key) {
        case Qt.Key_Escape:
            ShellState.closeDashboard();
            break;
        case Qt.Key_Up:
            _moveTo(at < 0 ? _rows.length - 1 : at - 1);
            break;
        case Qt.Key_Down:
            _moveTo(at + 1);
            break;
        case Qt.Key_Home:
            _moveTo(0);
            break;
        case Qt.Key_End:
            _moveTo(_rows.length - 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (at >= 0)
                currentSection.fileAction(currentFile);
            break;
        default:
            return;
        }
        event.accepted = true;
    }
    function _commit() {
        if (commitMessage.trim() !== "" && status && status.staged.length > 0 && !GitService.isRepoBusy(repoPath))
            GitService.commit(repoPath, commitMessage.trim());
    }

    // Local commit-message draft — cleared after a successful commit
    // (see the Connections below).
    property string commitMessage: ""

    Connections {
        target: GitService
        // Not onStatusUpdated: that also fires after stage, unstage and
        // refresh, which wiped the message while it was being written.
        function onActionSucceeded(repo, action) {
            if (repo === root.repoPath && action === "commit")
                commitMessageField.text = "";
        }
    }

    ColumnLayout {
        id: mainColumn
        anchors.fill: parent
        anchors.margins: 16 * root.uiScale
        spacing: 12 * root.uiScale

        // ── Header: repo name, branch, ahead/behind, refresh ──────
        // (X moved OUT of this row entirely — see below. A RowLayout
        // item only ever sits where the row's own content ends, which
        // isn't necessarily root's true corner; same lesson as
        // SystemMonitorTool's X earlier.)
        RowLayout {
            Layout.fillWidth: true
            // Reserve space so this row's own content doesn't slide
            // underneath the absolutely-positioned X.
            Layout.rightMargin: 34 * root.uiScale
            spacing: 12 * root.uiScale

            Rectangle {
                width: 40 * root.uiScale
                height: 40 * root.uiScale
                radius: Theme.radiusMedium * root.uiScale
                color: Theme.cardColor
                border.width: Theme.widgetBorderWidth
                border.color: Theme.borderColor
                LucideIcon {
                    anchors.centerIn: parent
                    icon: "git-branch"
                    size: 18 * root.uiScale
                    color: Theme.selected
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2 * root.uiScale
                Text {
                    text: root.repoName
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                    font.bold: true
                    elide: Text.ElideMiddle
                }
                Text {
                    text: {
                        if (!root.status)
                            return root.repoPath;
                        let s = root.status.branch || "(detached)";
                        if (root.status.upstream)
                            s += " → " + root.status.upstream;
                        else if (root._unpublished)
                            s += "  · not published";
                        else if (root._noRemote)
                            s += "  · no remote";
                        if (root.status.ahead > 0)
                            s += "  ↑" + root.status.ahead;
                        if (root.status.behind > 0)
                            s += "  ↓" + root.status.behind;
                        if (!root._noRemote)
                            s += "  · " + root._fetchedText();
                        return s;
                    }
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    opacity: 0.6
                }
            }

            IconButton {
                icon: "refresh-cw"
                size: 30 * root.uiScale
                variant: IconButton.Filled
                // Disabled while ANYTHING is pending for this repo
                // (not just "status" specifically) — refreshing while
                // a push/pull/commit is already in flight for the same
                // repo would just race it. isPending/isRepoBusy are
                // per-repo now (see GitService) — a request for a
                // DIFFERENT repo no longer affects this button at all.
                // Fetch: the status alone already refreshes by itself.
                enabled: !root._busy && !root._noRemote
                spinning: GitService.isPending(root.repoPath, "fetch")
                tooltipText: "Fetch from the remote"
                onTapped: GitService.fetch(root.repoPath, false)
            }
        }

        // ── Error banner ───────────────────────────────────────────
        // The short line; what git said in full opens under it.
        Rectangle {
            id: errorBanner
            property bool expanded: false
            readonly property string detail: root.currentError?.detail ?? ""
            Layout.fillWidth: true
            visible: root.currentError !== null
            onVisibleChanged: expanded = false
            implicitHeight: errorColumn.implicitHeight + 12 * root.uiScale
            radius: Theme.radiusMedium * root.uiScale
            color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.12)
            border.width: Theme.widgetBorderWidth > 0 ? 1 : 0
            border.color: Qt.rgba(Theme.color1.r, Theme.color1.g, Theme.color1.b, 0.40)

            ColumnLayout {
                id: errorColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12 * root.uiScale
                anchors.rightMargin: 6 * root.uiScale
                spacing: 4 * root.uiScale

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6 * root.uiScale
                    LucideIcon {
                        icon: "triangle-alert"
                        size: 13 * root.uiScale
                        color: Theme.color1
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.currentError ? root.currentError.action + ": " + root.currentError.message : ""
                        color: Theme.color1
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        wrapMode: Text.Wrap
                    }
                    IconButton {
                        visible: errorBanner.detail !== ""
                        icon: errorBanner.expanded ? "chevron-up" : "chevron-down"
                        size: 20 * root.uiScale
                        iconColor: Theme.color1
                        tooltipText: errorBanner.expanded ? "Hide details" : "What git said"
                        onTapped: errorBanner.expanded = !errorBanner.expanded
                    }
                    IconButton {
                        icon: "x"
                        size: 20 * root.uiScale
                        iconColor: Theme.color1
                        tooltipText: "Dismiss"
                        onTapped: GitService.dismissError(root.repoPath)
                    }
                }
                Text {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4 * root.uiScale
                    visible: errorBanner.expanded
                    text: errorBanner.detail
                    color: Theme.foreground
                    opacity: 0.8
                    font.family: "monospace"
                    font.pixelSize: Theme.fontCaption * root.uiScale
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                }
            }
        }

        // ── File lists ──────────────────────────────────────────────
        // Layout.preferredHeight (capped, content-driven) instead of
        // Layout.fillHeight — was stretching to fill whatever the
        // fixed 640px root left over, wasting huge empty space on a
        // clean repo. Now sizes to its own content up to
        // _maxFileListHeight, scrolling internally beyond that.
        CustomScrollView {
            id: filesScroll
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(root._maxFileListHeight * root.uiScale, filesColumn.implicitHeight)
            uiScale: root.uiScale
            clip: true

            ColumnLayout {
                id: filesColumn
                // Narrower than the full scroll-view width — reserves
                // room for CustomScrollBar (which otherwise sits right
                // on top of each row's stage/unstage button) without
                // touching CustomScrollView/CustomScrollBar themselves.
                width: parent.width - 16 * root.uiScale
                spacing: 14 * root.uiScale

                GitFileSection {
                    id: conflictsSection
                    uiScale: root.uiScale
                    keyFile: root.currentSection === conflictsSection ? root.currentFile : ""
                    onPointerFile: file => {
                        root._keyIndex = -1;
                        root.currentSection = file === "" ? null : conflictsSection;
                        root.currentFile = file;
                    }
                    title: "Conflicts"
                    files: root.status?.conflicted ?? []
                    actionIcon: "check"
                    actionTooltip: "Mark as resolved"
                    onFileAction: file => GitService.stage(root.repoPath, [file])
                }
                GitFileSection {
                    id: stagedSection
                    uiScale: root.uiScale
                    keyFile: root.currentSection === stagedSection ? root.currentFile : ""
                    onPointerFile: file => {
                        root._keyIndex = -1;
                        root.currentSection = file === "" ? null : stagedSection;
                        root.currentFile = file;
                    }
                    title: "Staged"
                    files: root.status ? root.status.staged : []
                    actionIcon: "minus"
                    actionTooltip: "Unstage"
                    onFileAction: file => GitService.unstage(root.repoPath, [file])
                    onSectionAction: () => GitService.unstage(root.repoPath, [])
                    sectionActionTooltip: "Unstage all"
                }
                GitFileSection {
                    id: changesSection
                    uiScale: root.uiScale
                    keyFile: root.currentSection === changesSection ? root.currentFile : ""
                    onPointerFile: file => {
                        root._keyIndex = -1;
                        root.currentSection = file === "" ? null : changesSection;
                        root.currentFile = file;
                    }
                    title: "Changes"
                    files: root.status ? root.status.unstaged : []
                    actionIcon: "plus"
                    actionTooltip: "Stage"
                    onFileAction: file => GitService.stage(root.repoPath, [file])
                    onSectionAction: () => GitService.stage(root.repoPath, root.status ? root.status.unstaged : [])
                    sectionActionTooltip: "Stage all"
                }
                GitFileSection {
                    id: untrackedSection
                    uiScale: root.uiScale
                    keyFile: root.currentSection === untrackedSection ? root.currentFile : ""
                    onPointerFile: file => {
                        root._keyIndex = -1;
                        root.currentSection = file === "" ? null : untrackedSection;
                        root.currentFile = file;
                    }
                    title: "Untracked"
                    files: root.status ? root.status.untracked : []
                    actionIcon: "plus"
                    actionTooltip: "Stage"
                    onFileAction: file => GitService.stage(root.repoPath, [file])
                    onSectionAction: () => GitService.stage(root.repoPath, root.status ? root.status.untracked : [])
                    sectionActionTooltip: "Stage all"
                }

                EmptyState {
                    Layout.fillWidth: true
                    visible: !!root.status && root.status.staged.length === 0 && root.status.unstaged.length === 0 && root.status.untracked.length === 0 && (root.status.conflicted ?? []).length === 0
                    uiScale: root.uiScale
                    icon: "circle-check"
                    title: "Working tree clean"
                    hint: "Nothing to commit"
                }
            }
        }

        // ── Commit + push/pull ─────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            SearchBar {
                id: commitMessageField
                Layout.fillWidth: true
                uiScale: root.uiScale
                placeholderText: "Commit message..."
                text: root.commitMessage
                onTextChanged: {
                    root.commitMessage = text;
                    GitService.setDraft(root.repoPath, text, "");
                }
                onAccepted: root._commit()
                // The list's arrows, from inside the message too.
                onKeyPressed: event => {
                    if (event.key === Qt.Key_Up || event.key === Qt.Key_Down)
                        root._handleKey(event);
                }
            }

            IconButton {
                icon: "check"
                size: 36 * root.uiScale
                iconSize: 16 * root.uiScale
                variant: IconButton.Filled
                tooltipText: "Commit staged changes"
                enabled: root.commitMessage.trim() !== "" && root.status && root.status.staged.length > 0 && !GitService.isRepoBusy(root.repoPath)
                spinning: GitService.isPending(root.repoPath, "commit")
                onTapped: root._commit()
            }

            IconButton {
                icon: "arrow-down"
                size: 36 * root.uiScale
                iconSize: 16 * root.uiScale
                variant: IconButton.Filled
                tooltipText: "Pull"
                enabled: !root._busy && !!root.status?.upstream
                spinning: GitService.isPending(root.repoPath, "pull")
                onTapped: GitService.pull(root.repoPath)
            }

            IconButton {
                size: 36 * root.uiScale
                iconSize: 16 * root.uiScale
                variant: IconButton.Filled
                icon: root._unpublished ? "cloud-upload" : "arrow-up"
                tooltipText: root._unpublished ? "Publish this branch" : "Push"
                enabled: !root._busy && !root._noRemote && !(root.status?.unborn ?? false)
                spinning: GitService.isPending(root.repoPath, "push") || GitService.isPending(root.repoPath, "publish")
                onTapped: root._pushOrPublish()
            }
        }
    }

    // Same "X" convention as Docker/SysMon/Settings —
    // ShellState.closeResumableComponent() closes the dashboard AND
    // forgets this as the backgrounded/resumable tool. Anchored
    // directly to root's own corner (NOT a RowLayout child) — see
    // SystemMonitorTool's own header comment for why that's more
    // reliable than relying on row content to end exactly at the true
    // edge.
    IconButton {
        anchors.top: parent.top
        anchors.right: parent.right
        icon: "x"
        size: 30 * root.uiScale
        variant: IconButton.Filled
        accent: Theme.color1
        tooltipText: "Close"
        onTapped: ShellState.closeResumableComponent()
    }
}
