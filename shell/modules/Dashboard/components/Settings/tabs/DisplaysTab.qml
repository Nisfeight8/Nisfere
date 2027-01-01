import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Where the screens sit and how each one runs. The work is done by Displays:
// a change is tried at once and goes back by itself unless it is kept.
Item {
    id: root
    property real uiScale: 1.0

    property string selected: ""
    readonly property var _config: Displays.draftOf(selected)
    readonly property var _monitor: Displays.monitorOf(selected)
    readonly property bool _locked: Displays.confirming

    Component.onCompleted: {
        Displays.refresh();
        if (Displays.monitors.length > 0)
            selected = Displays.monitors[0].name;
    }

    // Keep a screen picked, the first one when the picked one is gone.
    Connections {
        target: Displays
        function onMonitorsChanged() {
            if (!Displays.monitorOf(root.selected) && Displays.monitors.length > 0)
                root.selected = Displays.monitors[0].name;
        }
    }
    Component.onDestruction: {
        // Leaving the tab with a change tried but not kept: take it back now
        // rather than leave a countdown nobody sees.
        if (Displays.confirming)
            Displays.revert();
        else
            Displays.discard();
    }

    // ── What the picked screen can do ────────────────────────────────
    readonly property var _sizes: {
        if (!_monitor)
            return [];
        const seen = {};
        const sizes = [];
        for (const mode of _monitor.modes) {
            const id = mode.width + "x" + mode.height;
            if (!seen[id]) {
                seen[id] = true;
                sizes.push({
                    width: mode.width,
                    height: mode.height
                });
            }
        }
        return sizes.sort((a, b) => b.width * b.height - a.width * a.height);
    }
    readonly property var _rates: {
        if (!_monitor || !_config)
            return [];
        const rates = _monitor.modes.filter(x => x.width === _config.width && x.height === _config.height).map(x => x.refresh);
        return [...new Set(rates)].sort((a, b) => b - a);
    }
    readonly property var _mirrorTargets: {
        if (!_config)
            return [];
        return Displays.draft.filter(c => c.name !== _config.name && c.enabled && c.mirror === "").map(c => c.name);
    }
    // The last screen on the desktop can't go off or show another one.
    readonly property bool _onlyPlaced: _config !== null && _config.enabled && _config.mirror === "" && Displays.draft.filter(c => c.enabled && c.mirror === "").length === 1

    function _rate(r) {
        const n = +r;
        return (Math.abs(n - Math.round(n)) < 0.05 ? Math.round(n) : n.toFixed(2)) + " Hz";
    }

    SettingsPage {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: footer.visible ? footer.top : parent.bottom
        anchors.bottomMargin: footer.visible ? 12 * root.uiScale : 0
        uiScale: root.uiScale

        SettingsSection {
            uiScale: root.uiScale
            title: "Arrangement"
            description: "Drag a screen to another side of the others; it snaps to their edges. Nothing changes until Apply, and an applied change goes back by itself unless you keep it."

            Rectangle {
                id: board
                Layout.fillWidth: true
                Layout.preferredHeight: 190 * root.uiScale
                radius: Theme.radiusMedium
                color: Theme.backgroundAlt
                border.width: Theme.style.lineWidth // style-check: ok the screens' board shows in every style
                border.color: Theme.borderColor

                // The placed screens with their size on the desktop, and
                // the scale that fits all of them in here.
                readonly property var _placed: Displays.draft.filter(c => c.enabled && c.mirror === "").map(c => Object.assign({
                        size: Displays.logicalSize(c)
                    }, c))
                readonly property real _left: Math.min(...board._placed.map(c => c.x), 0)
                readonly property real _top: Math.min(...board._placed.map(c => c.y), 0)
                readonly property real _spanX: Math.max(1, Math.max(...board._placed.map(c => c.x + c.size.width)) - board._left)
                readonly property real _spanY: Math.max(1, Math.max(...board._placed.map(c => c.y + c.size.height)) - board._top)
                // Room for one more screen's width on the sides, to drag into.
                readonly property real _fit: Math.min((width - 40 * root.uiScale) / (_spanX * 1.6), (height - 40 * root.uiScale) / (_spanY * 1.6))
                readonly property real _originX: (width - _spanX * _fit) / 2 - _left * _fit
                readonly property real _originY: (height - _spanY * _fit) / 2 - _top * _fit

                Repeater {
                    model: board._placed
                    delegate: PickFrame {
                        id: screen
                        required property var modelData
                        readonly property bool picked: modelData.name === root.selected
                        property real _dx: 0
                        property real _dy: 0

                        x: board._originX + modelData.x * board._fit + _dx
                        y: board._originY + modelData.y * board._fit + _dy
                        z: drag.active ? 2 : picked ? 1 : 0
                        width: modelData.size.width * board._fit
                        height: modelData.size.height * board._fit
                        radius: Math.min(Theme.radiusSmall, 8) * root.uiScale
                        selected: picked
                        hovered: screenHover.hovered && !root._locked
                        opacity: drag.active ? 0.85 : 1

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 8 * root.uiScale
                            spacing: 2 * root.uiScale
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: screen.modelData.name
                                color: screen.picked ? Theme.selected : Theme.foreground
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                                font.bold: true
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: screen.modelData.width + "×" + screen.modelData.height
                                color: Theme.foreground
                                opacity: 0.6
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontCaption * root.uiScale
                            }
                        }

                        HoverHandler {
                            id: screenHover
                            cursorShape: root._locked ? Qt.ArrowCursor : drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        }
                        TapHandler {
                            onTapped: root.selected = screen.modelData.name
                        }
                        DragHandler {
                            id: drag
                            target: null
                            enabled: !root._locked && board._placed.length > 1
                            onActiveTranslationChanged: {
                                if (active) {
                                    screen._dx = activeTranslation.x;
                                    screen._dy = activeTranslation.y;
                                }
                            }
                            onActiveChanged: {
                                if (active) {
                                    root.selected = screen.modelData.name;
                                    return;
                                }
                                const x = screen.modelData.x + screen._dx / board._fit;
                                const y = screen.modelData.y + screen._dy / board._fit;
                                screen._dx = 0;
                                screen._dy = 0;
                                Displays.moveTo(screen.modelData.name, x, y);
                            }
                        }
                        Behavior on x {
                            enabled: !drag.active
                            Anim {
                                type: Anim.FastSpatial
                            }
                        }
                        Behavior on y {
                            enabled: !drag.active
                            Anim {
                                type: Anim.FastSpatial
                            }
                        }
                    }
                }
            }
        }

        // ── The picked one ───────────────────────────────────
        SettingsSection {
            uiScale: root.uiScale

            DisplayChoices {
                uiScale: root.uiScale
                locked: root._locked
                title: "Screen"
                options: Displays.draft.map(c => ({
                            label: c.name + (!c.enabled ? " (off)" : c.mirror !== "" ? " (mirror)" : ""),
                            on: c.name === root.selected,
                            pick: () => root.selected = c.name
                        }))
            }
            RowLayout {
                visible: root._config !== null
                Layout.fillWidth: true
                spacing: 12 * root.uiScale

                LucideIcon {
                    icon: root._config?.enabled ? "monitor" : "monitor-off"
                    size: 20 * root.uiScale
                    color: root._config?.enabled ? Theme.selected : Theme.foreground
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2 * root.uiScale
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root._monitor ? ([root._monitor.make, root._monitor.model].filter(x => x).join(" ") || root._monitor.name) : ""
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: root._onlyPlaced ? root.selected + " · the only screen on the desktop stays on" : root.selected
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        opacity: 0.5
                    }
                }
                ToggleSwitch {
                    checked: root._config?.enabled ?? false
                    uiScale: root.uiScale
                    enabled: !root._locked && !root._onlyPlaced
                    opacity: enabled ? 1 : 0.4
                    onToggled: Displays.change(root.selected, {
                        enabled: !checked
                    })
                }
            }
            DisplayChoices {
                uiScale: root.uiScale
                locked: root._locked
                visible: root._config?.enabled ?? false
                title: "Resolution"
                options: !root._config ? [] : root._sizes.map(s => ({
                            label: s.width + "×" + s.height,
                            on: root._config.width === s.width && root._config.height === s.height,
                            pick: () => Displays.setMode(root.selected, s.width, s.height)
                        }))
            }
            DisplayChoices {
                uiScale: root.uiScale
                locked: root._locked
                visible: (root._config?.enabled ?? false) && root._rates.length > 1
                title: "Refresh rate"
                options: root._rates.map(r => ({
                            label: root._rate(r),
                            on: root._config.refresh === r,
                            pick: () => Displays.change(root.selected, {
                                    refresh: r
                                })
                        }))
            }
            DisplayChoices {
                uiScale: root.uiScale
                locked: root._locked
                visible: (root._config?.enabled ?? false) && root._config.mirror === ""
                title: "Scale"
                options: root._config ? Displays.scalesFor(root._config.width, root._config.height).map(s => ({
                            label: Math.round(s * 100) + "%",
                            on: Math.abs(root._config.scale - s) < 0.001,
                            pick: () => Displays.change(root.selected, {
                                    scale: s
                                })
                        })) : []
            }
            DisplayChoices {
                uiScale: root.uiScale
                locked: root._locked
                visible: (root._config?.enabled ?? false) && root._config.mirror === ""
                title: "Rotation"
                options: !root._config ? [] : ["Normal", "90°", "180°", "270°"].map((label, i) => ({
                            label: label,
                            on: root._config.transform === i,
                            pick: () => Displays.change(root.selected, {
                                    transform: i
                                })
                        }))
            }
            DisplayChoices {
                uiScale: root.uiScale
                locked: root._locked
                // River can't show one screen on another.
                visible: Compositor.onHyprland && (root._config?.enabled ?? false) && root._mirrorTargets.length > 0 && !(root._onlyPlaced && root._config.mirror === "")
                title: "Mirror"
                options: [
                    {
                        label: "Off",
                        on: root._config?.mirror === "",
                        pick: () => Displays.change(root.selected, {
                                mirror: ""
                            })
                    }
                ].concat(root._mirrorTargets.map(name => ({
                            label: "Show " + name,
                            on: root._config.mirror === name,
                            pick: () => Displays.change(root.selected, {
                                    mirror: name
                                })
                        })))
            }
            SettingRow {
                visible: (root._config?.enabled ?? false) && root._config.vrr !== undefined
                uiScale: root.uiScale
                title: "Adaptive sync"
                description: "FreeSync, G-Sync: the screen waits for each frame of a game. Not every screen can, and some flicker"
                ToggleSwitch {
                    checked: root._config?.vrr ?? false
                    uiScale: root.uiScale
                    enabled: !root._locked
                    opacity: enabled ? 1 : 0.4
                    onToggled: Displays.change(root.selected, {
                        vrr: !checked
                    })
                }
            }
            // Kept settings for this screen, with the way back to automatic.
            SettingRow {
                visible: root._monitor !== null && (root._monitor.key in Displays.saved)
                uiScale: root.uiScale
                title: "Remembered for this screen"
                description: "It comes back like this whenever it is plugged in"
                TextButton {
                    compact: false
                    label: "Use automatic"
                    uiScale: root.uiScale
                    enabled: !root._locked
                    onTapped: Displays.forget(root.selected)
                }
            }
        }

        // ── Which screen ─────────────────────────────────────

    }

    // ── Apply, then keep or go back: always in sight ─────────────
    Card {
        id: footer
        visible: Displays.confirming || Displays.dirty || Displays.message !== ""
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        // In line with the cards above, which leave the scroll bar room.
        anchors.rightMargin: 12 * root.uiScale
        height: 56 * root.uiScale
        active: Displays.confirming

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16 * root.uiScale
            anchors.rightMargin: 10 * root.uiScale
            spacing: 8 * root.uiScale

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: {
                    if (Displays.confirming)
                        return "Keep these settings? Going back in " + Displays.countdown + " s";
                    if (Displays.message !== "")
                        return Displays.message;
                    return Displays.dirty ? "Not applied yet" : "";
                }
                color: Displays.confirming ? Theme.selected : Displays.messageIsError ? Theme.color1 : Theme.foreground
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                font.bold: Displays.confirming
                opacity: Displays.confirming || Displays.message !== "" ? 1 : 0.6
            }
            TextButton {
                compact: false
                visible: Displays.confirming
                label: "Revert"
                uiScale: root.uiScale
                onTapped: Displays.revert()
            }
            TextButton {
                compact: false
                variant: TextButton.Solid
                visible: Displays.confirming
                label: "Keep"
                uiScale: root.uiScale
                onTapped: Displays.keep()
            }
            TextButton {
                compact: false
                visible: !Displays.confirming && Displays.dirty
                label: "Discard"
                uiScale: root.uiScale
                onTapped: Displays.discard()
            }
            TextButton {
                compact: false
                variant: TextButton.Solid
                visible: !Displays.confirming && Displays.dirty
                label: "Apply"
                uiScale: root.uiScale
                onTapped: Displays.apply()
            }
        }
    }
}
