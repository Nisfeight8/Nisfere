pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.services

// What to share when a program asks for the screen (a call in the browser,
// OBS): a whole screen or one window. Only in Nisfere's own session: there
// share-picker, which the portal runs in nisfere-wm, asks for it. Hyprland's
// portal has a picker of its own.
//
// They talk through a folder that share-picker makes: "choices" has a line for
// each thing there is to share, NAME.png is a picture of each screen, and the
// line that was picked goes to the pipe "answer", or nothing for no.
Scope {
    id: root

    property string _folder: ""
    property var choices: []

    // "Monitor: eDP-1 And its description", "Window: The title (its id)"
    function _read(line) {
        const monitor = line.match(/^Monitor: (\S+)/);
        if (monitor)
            return {
                line: line,
                screen: monitor[1],
                window: ""
            };
        const window = line.match(/^Window: .*\(([^()]+)\)$/);
        return window ? {
            line: line,
            screen: "",
            window: window[1]
        } : null;
    }

    function answer(line) {
        if (_folder === "")
            return;
        // It waits no longer than two minutes: then the pipe isn't there.
        Quickshell.execDetached(["sh", "-c", '[ -p "$1/answer" ] && printf "%s\\n" "$2" > "$1/answer"', "_", _folder, line]);
        _folder = "";
        _forget.stop();
    }

    Timer {
        id: _forget
        interval: 120000
        onTriggered: root.answer("")
    }

    FileView {
        id: choicesFile
        // The second time too: or it would give the choices of the first.
        blockAllReads: true
        printErrors: false
    }

    IpcHandler {
        target: "share"

        // "ok" when it is open: the answer comes through the pipe.
        function pick(folder: string): string {
            if (root._folder !== "")
                return "busy";
            choicesFile.path = folder + "/choices";
            root.choices = choicesFile.text().split("\n").map(root._read).filter(c => c !== null);
            if (root.choices.length === 0)
                return "nothing to share";
            root._folder = folder;
            _forget.restart();
            return "ok";
        }
    }

    LazyLoader {
        active: root._folder !== ""

        PanelWindow {
            id: win

            screen: Quickshell.screens.find(s => s.name === ShellState.focusedScreenName) ?? Quickshell.screens[0]
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            readonly property real uiScale: Theme.scaleFor(screen)
            readonly property int columns: Math.max(1, Math.min(3, root.choices.length))
            readonly property real cardWidth: 230 * uiScale
            readonly property real cardHeight: 180 * uiScale
            readonly property real gap: 12 * uiScale
            property int current: 0

            function step(dx, dy) {
                current = GridNav.move(current, root.choices.length, columns, dx, dy);
                const top = Math.floor(current / columns) * (cardHeight + gap);
                view.contentY = Math.max(0, Math.min(Math.max(top + cardHeight - view.height, view.contentY), top));
            }

            WlrLayershell.namespace: "nisfere-shell" // for the blur rule in decoration.lua
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            TileBackground {
                anchors.fill: parent
                strength: 0.65
                Rectangle {
                    anchors.fill: parent
                    color: Theme.scrim
                    opacity: 0.4
                }
            }
            // Clicks outside don't cancel, as with the password.
            MouseArea {
                anchors.fill: parent
            }

            Item {
                id: panel
                anchors.centerIn: parent
                width: content.width + 48 * win.uiScale
                height: content.height + 48 * win.uiScale

                focus: true
                Keys.onPressed: event => {
                    switch (event.key) {
                    case Qt.Key_Escape:
                        root.answer("");
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                        root.answer(root.choices[win.current].line);
                        break;
                    case Qt.Key_Left:
                    case Qt.Key_Backtab:
                        win.step(-1, 0);
                        break;
                    case Qt.Key_Right:
                    case Qt.Key_Tab:
                        win.step(1, 0);
                        break;
                    case Qt.Key_Up:
                        win.step(0, -1);
                        break;
                    case Qt.Key_Down:
                        win.step(0, 1);
                        break;
                    default:
                        return;
                    }
                    event.accepted = true;
                }

                FloatingPanel {
                    anchors.fill: parent
                }

                Column {
                    id: content
                    anchors.centerIn: parent
                    // Never narrower than its words and button.
                    width: Math.max(420 * win.uiScale, win.columns * (win.cardWidth + win.gap) - win.gap)
                    spacing: 16 * win.uiScale

                    RowLayout {
                        width: parent.width
                        spacing: 12 * win.uiScale

                        LucideIcon {
                            icon: "monitor-up"
                            size: 22 * win.uiScale
                            color: Theme.selected
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2 * win.uiScale
                            Text {
                                Layout.fillWidth: true
                                text: "Share your screen"
                                color: Theme.foreground
                                elide: Text.ElideRight
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontTitle * win.uiScale
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "A program asks to see it. Pick what to show."
                                color: Theme.foreground
                                opacity: 0.75
                                elide: Text.ElideRight
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontBody * win.uiScale
                            }
                        }
                        TextButton {
                            uiScale: win.uiScale
                            compact: false
                            label: "Don't share"
                            onTapped: root.answer("")
                        }
                    }

                    CustomScrollView {
                        id: view
                        uiScale: win.uiScale
                        width: parent.width
                        height: Math.min(contentHeight, win.height * 0.65)

                        Grid {
                            id: grid
                            x: (parent.width - width) / 2
                            columns: win.columns
                            spacing: win.gap

                            Repeater {
                                model: root.choices

                                PreviewCard {
                                    id: card
                                    required property var modelData
                                    required property int index

                                    readonly property bool isScreen: modelData.screen !== ""
                                    readonly property var windowData: Compositor.windowByAddress[modelData.window]
                                    readonly property var entry: isScreen ? null : DesktopEntryService.lookup(windowData?.class)

                                    width: win.cardWidth
                                    height: win.cardHeight
                                    uiScale: win.uiScale
                                    selected: false
                                    highlighted: win.current === index
                                    label: isScreen ? modelData.screen : (windowData?.title || entry?.name || "Window")
                                    hint: isScreen ? "The whole screen" : (entry?.name ?? windowData?.class ?? "")
                                    onTapped: root.answer(modelData.line)

                                    // Taken before this opened: it would be in it.
                                    Image {
                                        id: screenPicture
                                        anchors.fill: parent
                                        visible: card.isScreen
                                        source: card.isScreen ? "file://" + root._folder + "/" + card.modelData.screen + ".png" : ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                    }
                                    WindowPreview {
                                        id: windowPicture
                                        anchors.centerIn: parent
                                        width: implicitWidth
                                        height: implicitHeight
                                        toplevel: card.isScreen ? null : ToplevelManager.toplevels.values.find(t => Compositor.addressOf(t) === card.modelData.window) ?? null
                                        address: card.modelData.window
                                        constraintSize: Qt.size(parent.width, parent.height)
                                    }
                                    LucideIcon {
                                        anchors.centerIn: parent
                                        visible: card.isScreen ? screenPicture.status !== Image.Ready : !windowPicture.hasContent
                                        icon: card.isScreen ? "monitor" : "app-window"
                                        size: 32 * win.uiScale
                                        color: Theme.foreground
                                        opacity: 0.6
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
