import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    readonly property var shared: ThemeState.shared
    readonly property var shell: ThemeState.shell

    function _debouncedSet(key, value, scope) {
        ThemeActions.setSettingDebounced(key, value, scope);
    }

    // Native OS file picker for choosing an avatar image — see chat
    // for why a real FileDialog rather than reusing the shell's own
    // @files search provider here. selectedFile comes back as a
    // file:// URL, not a plain path; AvatarService.setAvatarFromUrl
    // handles that conversion.
    FileDialog {
        id: avatarDialog
        title: "Choose profile picture"
        currentFolder: "file://" + Quickshell.env("HOME") + "/Pictures"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        fileMode: FileDialog.OpenFile
        onAccepted: AvatarService.setAvatarFromUrl(selectedFile)
    }

    CustomScrollView {
        anchors.fill: parent
        clip: true
        uiScale: root.uiScale

        ColumnLayout {
            width: parent.width
            spacing: 24 * root.uiScale

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 4 * root.uiScale
            }

            // ── Profile ──────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                Text {
                    text: "Profile"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14 * root.uiScale

                    Rectangle {
                        width: 64 * root.uiScale
                        height: 64 * root.uiScale
                        radius: width / 2
                        color: Theme.backgroundAlt
                        border.width: Theme.widgetBorderWidth
                        border.color: Theme.borderColor
                        clip: true

                        Image {
                            anchors.fill: parent
                            visible: AvatarService.hasAvatar
                            source: AvatarService.hasAvatar ? AvatarService.avatarPath : ""
                            fillMode: Image.PreserveAspectCrop
                            // Decode near the shown size, not the photo's full size.
                            sourceSize.width: width * 2
                            sourceSize.height: height * 2
                            asynchronous: true
                        }
                        LucideIcon {
                            anchors.centerIn: parent
                            visible: !AvatarService.hasAvatar
                            icon: "user"
                            size: 28 * root.uiScale
                            color: Theme.foreground
                            opacity: 0.4
                        }
                    }

                    ColumnLayout {
                        spacing: 6 * root.uiScale

                        Text {
                            text: "Profile Picture"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: "Shown on the lock screen and system drawer"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                        RowLayout {
                            spacing: 8 * root.uiScale

                            TextButton {
                                compact: false
                                icon: "image"
                                label: "Choose..."
                                uiScale: root.uiScale
                                Layout.preferredWidth: 110 * root.uiScale
                                Layout.preferredHeight: 32 * root.uiScale
                                onTapped: {
                                    avatarDialog.open();
                                }
                            }
                            IconButton {
                                icon: "x"
                                size: 32 * root.uiScale
                                iconSize: 14 * root.uiScale
                                variant: IconButton.Filled
                                accent: Theme.color1
                                visible: AvatarService.hasAvatar
                                tooltipText: "Remove"
                                onTapped: AvatarService.clearAvatar()
                            }
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Style ─────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 14 * root.uiScale

                Text {
                    text: "Style"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 14 * root.uiScale
                    rowSpacing: 14 * root.uiScale

                    Repeater {
                        model: Styles.names

                        StylePreview {
                            required property string modelData
                            Layout.fillWidth: true
                            preset: Styles.get(modelData)
                            selected: StyleSettings.style === modelData
                            uiScale: root.uiScale
                            onTapped: ThemeActions.setStyle(modelData)
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Corner Radius"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(radiusSlider.value) + "px"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: radiusSlider
                        Layout.fillWidth: true
                        from: 0
                        to: 40
                        stepSize: 1
                        uiScale: root.uiScale
                        value: root.shared.radius ?? 20
                        onMoved: root._debouncedSet("radius", Math.round(value), "shared")
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "Widget Outlines"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }
                    ToggleSwitch {
                        checked: root.shell.enableWidgetBorders ?? true
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("enableWidgetBorders", !checked, "shell")
                    }
                }

                OutlineColorPicker {
                    Layout.fillWidth: true
                    enabled: StyleSettings.enableWidgetBorders
                    uiScale: root.uiScale
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale
                        Text {
                            text: "Windows Follow Style"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Borders, gaps, shadows and how they move"
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                    }
                    ToggleSwitch {
                        checked: ThemeActions.windowsFollowStyle
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setWindowsFollowStyle(!checked)
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Motion (shared scope: Hyprland uses it too) ─────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "Animations"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        font.bold: true
                    }
                    ToggleSwitch {
                        checked: root.shared.animationsEnabled ?? true
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("animationsEnabled", !checked, "shared")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    enabled: root.shared.animationsEnabled ?? true
                    opacity: enabled ? 1 : 0.4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Animation Speed"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: speedSlider.value.toFixed(1) + "x"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: speedSlider
                        Layout.fillWidth: true
                        from: 0.5
                        to: 2
                        stepSize: 0.1
                        uiScale: root.uiScale
                        value: root.shared.animationSpeed ?? 1
                        onMoved: root._debouncedSet("animationSpeed", Math.round(value * 10) / 10, "shared")
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── General (shared scope) ──────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                Text {
                    text: "General"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Workspaces Per Monitor"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(workspacesSlider.value)
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: workspacesSlider
                        Layout.fillWidth: true
                        from: 1
                        to: 20
                        stepSize: 1
                        uiScale: root.uiScale

                        value: root.shared.workspacesPerMonitor ?? 10
                        onMoved: root._debouncedSet("workspacesPerMonitor", Math.round(value), "shared")
                    }
                }

                // The font: the style's own, or one picked from a list
                // that opens in place (a floating one would be clipped by
                // the page).
                ColumnLayout {
                    id: fontPicker
                    Layout.fillWidth: true
                    spacing: 6 * root.uiScale

                    property bool open: false
                    readonly property bool _follow: ThemeActions.fontFollowsStyle
                    readonly property string _current: root.shared.fontName ?? ThemeActions.defaultFont
                    readonly property string _query: fontSearch.text.trim().toLowerCase()
                    // "" stands for Follow style.
                    readonly property var _rows: {
                        const fonts = ThemeActions.pickableFonts.filter(f => _query === "" || f.toLowerCase().includes(_query));
                        return (_query === "" || "follow style".includes(_query) ? [""] : []).concat(fonts);
                    }

                    function toggle() {
                        open = !open;
                        if (open) {
                            fontSearch.text = "";
                            fontSearch.input.forceActiveFocus();
                            // Once the list has its rows.
                            Qt.callLater(() => fontList.positionViewAtIndex(Math.max(0, _rows.indexOf(_follow ? "" : _current)), ListView.Center));
                        }
                    }
                    function pick(family) {
                        open = false;
                        if (family === "")
                            ThemeActions.setFontFollowsStyle(true);
                        else if (_follow || family !== _current)
                            ThemeActions.setFont(family);
                    }

                    Text {
                        text: "Font"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }

                    PickFrame {
                        id: fontField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40 * root.uiScale
                        radius: Theme.radius / 2
                        selected: fontPicker.open
                        hovered: fontFieldHover.hovered

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12 * root.uiScale
                            anchors.rightMargin: 12 * root.uiScale
                            spacing: 8 * root.uiScale

                            Text {
                                text: fontPicker._follow ? "Follow style" : fontPicker._current
                                color: Theme.foreground
                                font.family: fontPicker._current
                                font.pixelSize: Theme.fontBody * root.uiScale
                            }
                            Text {
                                Layout.fillWidth: true
                                visible: fontPicker._follow
                                text: "· " + fontPicker._current
                                elide: Text.ElideRight
                                color: Theme.foreground
                                opacity: 0.5
                                font.family: fontPicker._current
                                font.pixelSize: Theme.fontBody * root.uiScale
                            }
                            Item {
                                Layout.fillWidth: true
                                visible: !fontPicker._follow
                            }
                            LucideIcon {
                                icon: fontPicker.open ? "chevron-up" : "chevron-down"
                                size: 16 * root.uiScale
                                color: Theme.foreground
                            }
                        }
                        HoverHandler {
                            id: fontFieldHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: fontPicker.toggle()
                        }
                    }
                    // A font of one's own stays put when the style changes:
                    // say so, or it looks like the style broke.
                    Text {
                        Layout.fillWidth: true
                        visible: !fontPicker._follow
                        text: "Stays the same in every style · pick Follow style to change it with the style"
                        wrapMode: Text.WordWrap
                        color: Theme.foreground
                        opacity: 0.5
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: fontPicker.open
                        spacing: 6 * root.uiScale

                        SearchBar {
                            id: fontSearch
                            Layout.fillWidth: true
                            placeholderText: "Find a font…"
                            uiScale: root.uiScale
                            onAccepted: {
                                if (fontPicker._rows.length > 0)
                                    fontPicker.pick(fontPicker._rows[0]);
                            }
                            onKeyPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    fontPicker.open = false;
                                    event.accepted = true;
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(fontList.contentHeight, 280 * root.uiScale)
                            visible: fontPicker._rows.length > 0
                            radius: Theme.radius / 2
                            color: Theme.backgroundAlt
                            clip: true

                            ListView {
                                id: fontList
                                anchors.fill: parent
                                anchors.margins: 4 * root.uiScale
                                model: fontPicker.open ? fontPicker._rows : []
                                boundsBehavior: Flickable.StopAtBounds
                                clip: true
                                spacing: 2 * root.uiScale

                                // Plain rows; a frame only on the one in use.
                                delegate: Rectangle {
                                    id: fontRow
                                    required property string modelData
                                    readonly property bool _isFollow: modelData === ""
                                    readonly property bool _on: _isFollow ? fontPicker._follow : !fontPicker._follow && modelData === fontPicker._current
                                    width: ListView.view.width
                                    height: 36 * root.uiScale
                                    radius: Theme.radiusSmall
                                    color: fontRowHover.hovered ? Qt.alpha(Theme.foreground, 0.08) : "transparent"
                                    border.width: _on ? Theme.style.lineWidth : 0
                                    border.color: Theme.selected

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10 * root.uiScale
                                        anchors.rightMargin: 10 * root.uiScale
                                        spacing: 8 * root.uiScale

                                        Text {
                                            text: fontRow._isFollow ? "Follow style" : fontRow.modelData
                                            color: fontRow._on ? Theme.selected : Theme.foreground
                                            // Each font shown in itself.
                                            font.family: fontRow._isFollow ? Theme.fontName : fontRow.modelData
                                            font.pixelSize: Theme.fontBody * root.uiScale
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: fontRow._isFollow ? "· " + ThemeActions.styleFont(ThemeActions.currentStyle) : ""
                                            elide: Text.ElideRight
                                            color: Theme.foreground
                                            opacity: 0.5
                                            font.family: Theme.fontName
                                            font.pixelSize: Theme.fontCaption * root.uiScale
                                        }
                                        LucideIcon {
                                            visible: fontRow._on
                                            icon: "check"
                                            size: 16 * root.uiScale
                                            color: Theme.selected
                                        }
                                    }
                                    HoverHandler {
                                        id: fontRowHover
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                    TapHandler {
                                        onTapped: fontPicker.pick(fontRow.modelData)
                                    }
                                }
                            }
                        }
                        Text {
                            visible: fontPicker._rows.length === 0
                            text: "No installed font by that name"
                            color: Theme.foreground
                            opacity: 0.5
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                        }
                    }
                }
            }

            InfoDivider {
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
            }

            // ── Shell layout (shell scope) ───────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20 * root.uiScale
                Layout.rightMargin: 20 * root.uiScale
                spacing: 12 * root.uiScale

                Text {
                    text: "Shell Layout"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 14 * root.uiScale
                    rowSpacing: 14 * root.uiScale
                    uniformCellWidths: true

                    Repeater {
                        model: ScreenLayouts.names

                        ScreenLayoutPreview {
                            required property string modelData
                            Layout.fillWidth: true
                            name: modelData
                            uiScale: root.uiScale
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale
                        Text {
                            text: "Floating Bar"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Separate islands and panels, without the frame around the screen"
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                    }
                    ToggleSwitch {
                        checked: Theme.floatingBar
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setFloatingBar(!checked)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2 * root.uiScale
                        Text {
                            text: "Song in the Bar"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "What's playing, next to the clock, in a bar across the screen"
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                            opacity: 0.5
                        }
                    }
                    ToggleSwitch {
                        checked: root.shell.barShowSong ?? false
                        uiScale: root.uiScale
                        onToggled: ThemeActions.setSetting("barShowSong", !checked, "shell")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Bar Height"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(barHeightSlider.value) + "px"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: barHeightSlider
                        Layout.fillWidth: true
                        from: 30
                        to: 80
                        stepSize: 1
                        uiScale: root.uiScale

                        value: root.shell.barHeight ?? 50
                        onMoved: root._debouncedSet("barHeight", Math.round(value), "shell")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    opacity: enabled ? 1.0 : 0.4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: Theme.floatingBar ? "Gap Around Panels" : "Screen Border Size"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: Math.round(screenBorderSlider.value) + "px"
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: screenBorderSlider
                        Layout.fillWidth: true
                        from: 1
                        to: 20
                        stepSize: 1
                        uiScale: root.uiScale

                        value: root.shell.screenBorderSize ?? 10
                        onMoved: root._debouncedSet("screenBorderSize", Math.round(value), "shell")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4 * root.uiScale
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Widget Opacity"
                            color: Theme.foreground
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                        }
                        Text {
                            text: widgetOpacitySlider.value.toFixed(2)
                            color: Theme.selected
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontBody * root.uiScale
                            font.bold: true
                        }
                    }
                    CustomSlider {
                        id: widgetOpacitySlider
                        Layout.fillWidth: true
                        from: 0.0
                        to: 1.0
                        uiScale: root.uiScale
                        value: root.shell.widgetOpacity ?? 1.0
                        onMoved: ThemeActions.setOpacity(value)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 12 * root.uiScale
            }
        }
    }
}
