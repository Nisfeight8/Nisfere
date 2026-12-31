import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.services

// A picture of what is in a window, on this workspace or another. Give it a
// size, or a constraintSize to fit in.
//
// Hyprland hands the shell the window's own frames. River doesn't in a way
// that Quickshell knows, so there grim takes pictures of it.
Item {
    id: root

    // From Quickshell's ToplevelManager; null shows nothing, and costs
    // nothing.
    required property var toplevel
    // The same window's address, see Compositor.
    required property string address
    property bool live: false
    property size constraintSize: Qt.size(0, 0)

    readonly property bool hasContent: loader.item?.hasContent ?? false

    implicitWidth: loader.item?.implicitWidth ?? 0
    implicitHeight: loader.item?.implicitHeight ?? 0

    Loader {
        id: loader
        anchors.fill: parent
        sourceComponent: Compositor.onHyprland ? framesComponent : picturesComponent
    }

    Component {
        id: framesComponent
        ScreencopyView {
            captureSource: root.toplevel
            constraintSize: root.constraintSize
            live: root.live

            // Delayed via Qt.callLater — calling captureFrame() immediately
            // in onCompleted fires before the recording context is fully
            // established (ScreencopyView logs "Cannot capture frame, as
            // no recording context is ready"). Pushing it to the next
            // event loop tick gives it time to finish setting up first.
            Component.onCompleted: if (!live)
                Qt.callLater(() => captureFrame())
        }
    }

    Component {
        id: picturesComponent
        Item {
            id: picture

            // Stays while the next picture loads, or what shows this would
            // blink with each one.
            property bool hasContent: false
            readonly property string subject: root.toplevel ? root.address : ""
            readonly property size windowSize: {
                const size = Compositor.windowByAddress[root.address]?.size;
                return size ? Qt.size(size[0], size[1]) : Qt.size(0, 0);
            }
            readonly property real _fit: windowSize.width > 0 && windowSize.height > 0 ? Math.min(root.constraintSize.width / windowSize.width, root.constraintSize.height / windowSize.height) : 0

            // In turns, so that the one on show isn't written over. The
            // runtime folder is in memory, and only the user's.
            readonly property string _file: Paths.runtime + "/nisfere-preview-" + Math.random().toString(36).slice(2)
            property int _turn: 0

            // How large the window is in the picture being taken.
            property size _expected: Qt.size(0, 0)
            // How much larger than the window the picture on show is.
            property real _extraX: 1
            property real _extraY: 1

            implicitWidth: windowSize.width * _fit
            implicitHeight: windowSize.height * _fit
            clip: _extraX > 1 || _extraY > 1

            // River's pictures have everything the program draws, also outside
            // its window: Firefox has something invisible above and to the
            // left of it, which comes out black. The window is what remains at
            // the bottom right, and only that shows.
            Image {
                id: image
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: parent.width * picture._extraX
                height: parent.height * picture._extraY
                asynchronous: true
                cache: false
                // The last one stays until the next is there.
                retainWhileLoading: true
                onStatusChanged: {
                    if (status !== Image.Ready)
                        return;
                    picture._extraX = picture.extra(implicitWidth, picture._expected.width);
                    picture._extraY = picture.extra(implicitHeight, picture._expected.height);
                    picture.hasContent = true;
                }
            }

            // A pixel or two is only the rounding.
            function extra(got, expected) {
                return expected > 0 && got > expected + 2 ? got / expected : 1;
            }

            function take() {
                // Not while the last one loads: _expected is still for that.
                if (subject === "" || grim.running || image.status === Image.Loading)
                    return;
                const shownWidth = Math.max(root.width, implicitWidth) * Screen.devicePixelRatio;
                const scale = windowSize.width > 0 ? Math.min(1, Math.max(0.05, shownWidth / windowSize.width)) : 1;
                _expected = Qt.size(windowSize.width * scale, windowSize.height * scale);
                _turn = 1 - _turn;
                grim.command = ["grim", "-l", "1", "-s", scale.toFixed(3), "-T", subject, _file + _turn + ".png"];
                grim.running = true;
            }
            onSubjectChanged: {
                if (subject === "") {
                    image.source = "";
                    hasContent = false;
                } else
                    Qt.callLater(take);
            }
            // Once its place in the layout is known, for the right size.
            Component.onCompleted: Qt.callLater(take)
            Component.onDestruction: Quickshell.execDetached(["rm", "-f", _file + "0.png", _file + "1.png"])

            Process {
                id: grim
                onExited: code => {
                    if (code === 0 && picture.subject !== "")
                        image.source = "file://" + picture._file + picture._turn + ".png";
                }
            }
            // Each picture is a program started: a few a second is enough
            // to see what goes on in there.
            Timer {
                interval: 500
                repeat: true
                running: root.live && picture.subject !== ""
                onTriggered: picture.take()
            }
        }
    }
}
