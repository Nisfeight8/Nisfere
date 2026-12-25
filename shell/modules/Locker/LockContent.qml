import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

// Everything on the lock screen. It comes up from the plain wallpaper,
// which blurs and darkens while the clock and the password field appear,
// and goes back the same way once unlocked.
Item {
    id: root

    required property var screen
    property bool unlocking: false

    readonly property real uiScale: Theme.scaleFor(screen)
    property bool isAuthenticating: false

    // 0 = plain wallpaper, 1 = fully there.
    property real reveal: 0
    Component.onCompleted: revealAnim.start()
    onUnlockingChanged: {
        if (!unlocking)
            return;
        revealAnim.stop();
        leaveAnim.start();
    }

    Anim {
        id: revealAnim
        target: root
        property: "reveal"
        to: 1
        type: Anim.StandardLarge
    }
    SequentialAnimation {
        id: leaveAnim
        // A moment for the ring to close. Locker waits for all of it.
        PauseAnimation {
            duration: 120
        }
        Anim {
            target: root
            property: "reveal"
            to: 0
            type: Anim.Resize
        }
    }

    Connections {
        target: LockerService

        function onFailed(errorMessage) {
            root.isAuthenticating = false;
            dots.falling = true;
            passwordInput.text = "";
            errorText.text = errorMessage;
            errorText.opacity = 1;
            passwordInput.hasError = true;
            passwordInput.forceActiveFocus();
            errorTimer.restart();
            shake.restart();
        }
    }

    function _clearError() {
        errorText.opacity = 0;
        passwordInput.hasError = false;
    }

    Timer {
        id: errorTimer
        interval: 2500
        onTriggered: root._clearError()
    }

    Keys.onEscapePressed: {
        passwordInput.text = "";
        errorTimer.stop();
        root._clearError();
    }

    MouseArea {
        anchors.fill: parent
        onClicked: passwordInput.forceActiveFocus()
    }

    // ── Wallpaper ─────────────────────────────────────────────────
    Image {
        id: wallpaper
        anchors.fill: parent
        source: Theme.wallpaper
        // Decode at screen size instead of the wallpaper's own size.
        sourceSize: root.screen ? Qt.size(root.screen.width * root.screen.devicePixelRatio, root.screen.height * root.screen.devicePixelRatio) : undefined
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        // blurMax stays fixed: only `blur` is cheap to animate.
        blurEnabled: true
        blurMax: 48
        blur: root.reveal
        autoPaddingEnabled: false
    }
    Rectangle {
        anchors.fill: parent
        color: "black" // style-check: ok the lock screen's text is white on any palette
        opacity: 0.5 * root.reveal
    }

    // ── Clock and password ────────────────────────────────────────
    ColumnLayout {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1 - root.reveal) * 24 * root.uiScale
        spacing: 40 * root.uiScale
        opacity: root.reveal

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 0

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatTime(TimeService.date, "HH:mm")
                color: "white" // style-check: ok over the dimmed wallpaper
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: 100 * root.uiScale
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDate(TimeService.date, "dddd, d MMMM")
                color: "white" // style-check: ok over the dimmed wallpaper
                font.family: Theme.fontName
                font.pixelSize: Theme.fontHeading * root.uiScale
                opacity: 0.7
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 20 * root.uiScale

            Item {
                id: avatarBadge
                width: 100 * root.uiScale
                height: 100 * root.uiScale
                Layout.alignment: Qt.AlignHCenter

                readonly property string _avatarSource: AvatarService.hasAvatar ? "file://" + AvatarService.avatarPath : ""

                // OpacityMask, not clip+radius — clip only ever clips to the
                // plain rectangular bounding box in QtQuick, it ignores radius
                // entirely for child clipping purposes, so the image was
                // rendering square underneath despite the rounded border/
                // background drawn around it. Same pattern already used
                // correctly for album art in the Media tab, and just applied to
                // SystemDrawerHeader's own avatar the same way.
                Image {
                    id: avatarImage
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: avatarBadge._avatarSource
                    asynchronous: true
                    cache: false
                    visible: false
                    sourceSize.width: width * 2
                    sourceSize.height: height * 2
                }
                Rectangle {
                    id: avatarCircleMask
                    anchors.fill: parent
                    color: "black"  // style-check: ok a mask, only its shape counts
                    radius: width / 2
                    visible: false
                }
                OpacityMask {
                    anchors.fill: parent
                    maskSource: avatarCircleMask
                    source: avatarImage
                    visible: avatarBadge._avatarSource !== ""
                }
                Rectangle {
                    anchors.fill: parent
                    border.color: Theme.borderColor
                    border.width: Theme.strongBorderWidth
                    color: "transparent"
                    radius: width / 2
                    visible: avatarBadge._avatarSource !== ""
                }
                Rectangle {
                    anchors.fill: parent
                    border.color: Theme.borderColor
                    border.width: Theme.strongBorderWidth
                    color: Theme.backgroundAlt
                    radius: width / 2
                    visible: avatarBadge._avatarSource === ""

                    LucideIcon {
                        anchors.centerIn: parent
                        icon: "user"
                        size: 50 * root.uiScale
                        color: Theme.foreground
                    }
                }

                LockRing {
                    id: ring
                    anchors.fill: parent
                    anchors.margins: -9 * root.uiScale
                    uiScale: root.uiScale
                    checking: root.isAuthenticating
                    success: root.unlocking
                    failed: passwordInput.hasError
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: SystemInfo.username
                color: "white" // style-check: ok over the dimmed wallpaper
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: 24 * root.uiScale
            }

            TextField {
                id: passwordInput
                property bool hasError: false

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 260 * root.uiScale
                Layout.preferredHeight: 46 * root.uiScale
                echoMode: TextInput.Password
                enabled: !root.isAuthenticating

                // Its own text is hidden: PasswordDots draws it.
                color: "transparent"
                selectionColor: "transparent"
                selectedTextColor: "transparent"
                cursorDelegate: Item {}

                property int _lastLength: 0
                onTextChanged: {
                    const typed = length > _lastLength;
                    // Not when it is cleared after a wrong password.
                    if (!dots.falling || typed)
                        ring.pulse(!typed);
                    if (typed) {
                        dots.falling = false;
                        hasError = false;
                    }
                    _lastLength = length;
                }

                transform: Translate {
                    id: shakeOffset
                }
                // Side to side a few times, each one smaller.
                SequentialAnimation {
                    id: shake
                    NumberAnimation {
                        target: shakeOffset
                        property: "x"
                        to: -12 * root.uiScale
                        duration: 50
                        easing.type: Easing.InOutQuad
                    }
                    NumberAnimation {
                        target: shakeOffset
                        property: "x"
                        to: 10 * root.uiScale
                        duration: 70
                        easing.type: Easing.InOutQuad
                    }
                    NumberAnimation {
                        target: shakeOffset
                        property: "x"
                        to: -7 * root.uiScale
                        duration: 70
                        easing.type: Easing.InOutQuad
                    }
                    NumberAnimation {
                        target: shakeOffset
                        property: "x"
                        to: 4 * root.uiScale
                        duration: 70
                        easing.type: Easing.InOutQuad
                    }
                    NumberAnimation {
                        target: shakeOffset
                        property: "x"
                        to: 0
                        duration: 70
                        easing.type: Easing.InOutQuad
                    }
                }

                background: Rectangle {
                    color: Theme.backgroundAlt
                    radius: Theme.radius
                    border.color: passwordInput.hasError ? Theme.color1 : (passwordInput.activeFocus ? Theme.selected : Theme.borderColor)
                    border.width: Theme.strongBorderWidth

                    Behavior on border.color {
                        AnimColor {
                            type: Anim.FastEffects
                        }
                    }
                }

                onAccepted: {
                    if (text.length === 0)
                        return;
                    root.isAuthenticating = true;
                    errorText.opacity = 0;
                    LockerService.authenticate(text);
                }

                Component.onCompleted: forceActiveFocus()

                Text {
                    anchors.centerIn: parent
                    text: "Enter password..."
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                    opacity: passwordInput.length === 0 ? 0.4 : 0
                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }
                }

                PasswordDots {
                    id: dots
                    anchors.fill: parent
                    anchors.leftMargin: 16 * root.uiScale
                    anchors.rightMargin: 16 * root.uiScale
                    uiScale: root.uiScale
                    count: passwordInput.length
                }
            }

            Text {
                id: errorText
                Layout.alignment: Qt.AlignHCenter
                color: Theme.color1
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
                opacity: 0
                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            // ── Power actions ─────────────────────────────────────
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 10 * root.uiScale
                spacing: 16 * root.uiScale

                CircularActionButton {
                    icon: "rotate-ccw"
                    label: "Restart"
                    onTapped: PowerService.reboot()
                }
                CircularActionButton {
                    icon: "moon"
                    label: "Suspend"
                    onTapped: PowerService.suspend()
                }
                CircularActionButton {
                    icon: "power"
                    label: "Shut Down"
                    onTapped: PowerService.poweroff()
                }
            }
        }
    }

    // ── Footer ────────────────────────────────────────────────────
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: (60 - (1 - root.reveal) * 24) * root.uiScale
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 24 * root.uiScale
        opacity: root.reveal

        LockChip {
            readonly property var info: Icons.getWeatherInfo(WeatherService.weatherCode, WeatherService.isDay)
            visible: WeatherService.ready
            uiScale: root.uiScale
            icon: info.icon
            iconColor: info.color
            text: Math.round(WeatherService.temperature) + "°C"
        }
        LockMedia {
            visible: MediaService.hasPlayer
            uiScale: root.uiScale
        }
        LockChip {
            uiScale: root.uiScale
            icon: "keyboard"
            text: KeyboardService.getShort(KeyboardService.currentLayout)
            clickable: KeyboardService.availableLayouts.length > 1
            onTapped: {
                KeyboardService.toggleLayout();
                passwordInput.forceActiveFocus();
            }
        }
    }
}
