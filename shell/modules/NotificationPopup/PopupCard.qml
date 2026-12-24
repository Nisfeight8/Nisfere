pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// One card of the popup. Next to others it is more compact, and only
// shows its action buttons when it is the newest or under the pointer.
Item {
    id: root

    required property PopupEntry entry
    required property real uiScale
    required property bool compact
    required property bool newest

    readonly property var notif: entry.notif
    readonly property bool hasImage: NotificationService.hasPicture(notif)
    readonly property bool showActions: (notif?.actions?.length ?? 0) > 0 && (!compact || newest || hover.hovered)
    readonly property color accent: entry.isCritical ? Theme.color1 : Theme.selected
    readonly property real _padding: (compact ? 12 : 0) * uiScale

    implicitHeight: Math.ceil(column.implicitHeight + _padding + (compact ? _padding : 7 * uiScale))
    clip: true

    HoverHandler {
        id: hover
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.backgroundAlt
        border.width: root.entry.isCritical ? Theme.style.lineWidth : Theme.widgetBorderWidth
        border.color: root.entry.isCritical ? root.accent : Theme.borderColor
        opacity: root.compact ? 1 : 0
        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    ColumnLayout {
        id: column
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: root._padding
            rightMargin: root._padding
            topMargin: root._padding
        }
        spacing: (root.compact ? 8 : 12) * root.uiScale

        // ── Time left ─────────────────────────────────────────────
        ProgressLine {
            Layout.fillWidth: true
            uiScale: root.uiScale
            value: root.entry.progress
            color: root.accent
            trackColor: "transparent"
        }

        // ── Icon and text ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 13 * root.uiScale

            Rectangle {
                id: iconBadge
                readonly property real _size: (!root.hasImage ? 36 : root.compact ? 48 : 80) * root.uiScale
                readonly property string _imageSource: NotificationService.imageFor(root.notif)

                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: _size
                Layout.preferredHeight: _size
                border.color: Theme.borderColor
                border.width: Theme.widgetBorderWidth
                color: Theme.backgroundAlt
                radius: Theme.radius * 1.2

                LucideIcon {
                    anchors.centerIn: parent
                    icon: root.entry.isCritical ? "triangle-alert" : "bell"
                    color: root.accent
                    size: 24 * root.uiScale
                    visible: iconBadge._imageSource === "" || badgeImage.status === Image.Error
                }

                Image {
                    id: badgeImage
                    anchors {
                        fill: parent
                        margins: root.hasImage ? 0 : (8 * root.uiScale)
                    }
                    fillMode: Image.PreserveAspectCrop
                    source: iconBadge._imageSource
                    asynchronous: true
                    // Fixed, or it would reload when the card gets compact.
                    sourceSize.width: 80 * root.uiScale
                    sourceSize.height: 80 * root.uiScale
                    visible: iconBadge._imageSource !== ""

                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                Layout.fillWidth: true
                spacing: (root.compact ? 2 : 4) * root.uiScale

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: root.notif.nAppName.toUpperCase()
                        color: root.accent
                        elide: Text.ElideRight
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                    }

                    // How many this card stands for
                    Rectangle {
                        visible: root.entry.items.length > 1
                        implicitWidth: Math.max(implicitHeight, countText.implicitWidth + 10 * root.uiScale)
                        implicitHeight: countText.implicitHeight + 2 * root.uiScale
                        radius: height / 2
                        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.15)

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: root.entry.items.length
                            color: root.accent
                            font.bold: true
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontCaption * root.uiScale
                        }
                    }

                    Text {
                        text: root.notif.timeReceived
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        opacity: 0.6
                    }

                    IconButton {
                        Layout.leftMargin: 4 * root.uiScale
                        icon: "x"
                        size: 24 * root.uiScale
                        iconSize: 14 * root.uiScale
                        accent: Theme.color1
                        solidHover: true
                        radius: size / 2
                        onTapped: NotificationService.dismissMany(root.entry.items)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.notif.nSummary
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * root.uiScale
                }

                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.notif.nBody
                    color: Theme.foreground
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    maximumLineCount: root.compact ? 2 : 3
                    opacity: 0.8
                    wrapMode: Text.Wrap
                }
            }
        }

        // ── Actions ───────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 12 * root.uiScale
            visible: root.showActions

            Repeater {
                model: root.notif?.actions ?? []

                delegate: Rectangle {
                    id: actionBtn
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: (root.compact ? 30 : 36) * root.uiScale
                    radius: Theme.radiusButton
                    border.width: Theme.widgetBorderWidth
                    border.color: Theme.borderColor
                    color: actionHover.hovered ? Theme.selected : Theme.buttonFill(Theme.selected, Theme.buttonColor)
                    Behavior on color {
                        AnimColor {
                            type: Anim.FastEffects
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 12 * root.uiScale)
                        // The notification's actions go a moment before the
                        // card does, when it closes.
                        text: actionBtn.modelData?.text ?? ""
                        color: actionHover.hovered ? Theme.accentText : Theme.foreground
                        elide: Text.ElideRight
                        font.bold: true
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody * root.uiScale
                        Behavior on color {
                            AnimColor {
                                type: Anim.FastEffects
                            }
                        }
                    }

                    HoverHandler {
                        id: actionHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: {
                            // Invoking can already close it and switch the
                            // card to the one before.
                            const notif = root.notif;
                            actionBtn.modelData?.invoke();
                            Qt.callLater(() => NotificationService.dismissNotification(notif));
                        }
                    }
                }
            }
        }
    }
}
