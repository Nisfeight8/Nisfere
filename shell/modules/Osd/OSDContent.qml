import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core

Item {
    id: content

    required property string osdIconName
    required property string osdTitleText
    required property string osdSubtitleText
    required property real osdValueNum
    required property bool osdMutedFlag
    required property bool showBarFlag
    required property bool showCountdownFlag

    // Computed locally — this component is loaded from two different
    // hosting contexts (OSD.qml's drawer mode via contentComponent,
    // and its popup mode via direct instantiation), so rather than
    // relying on either wrapper to remember to pass uiScale down
    // (same class of bug we've hit before), it resolves its own
    // screen directly, same self-sufficient pattern as StyledToolTip.
    readonly property real uiScale: Theme.scaleFor(QsWindow.window?.screen)

    implicitWidth: 260 * uiScale
    implicitHeight: contentColumn.implicitHeight + (32 * uiScale)

    Rectangle {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: 1
            leftMargin: Theme.radius
            rightMargin: Theme.radius
        }
        height: 1
        color: Theme.foreground
        opacity: 0.06
    }

    RowLayout {
        id: contentColumn
        anchors {
            fill: parent
            margins: 16 * content.uiScale
        }
        spacing: 14 * content.uiScale

        // ── Icon badge (or countdown number) ──────────────────────────
        IconDisc {
            Layout.alignment: Qt.AlignVCenter
            uiScale: content.uiScale
            size: 42 * content.uiScale
            icon: content.osdIconName
            text: content.showCountdownFlag ? Math.round(content.osdValueNum) : ""
            tone: content.osdMutedFlag ? Theme.foregroundAlt : Theme.selected
        }

        // ── Title + bar / subtitle ─────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 6 * content.uiScale

            RowLayout {
                Layout.fillWidth: true
                spacing: 8 * content.uiScale

                Text {
                    Layout.fillWidth: true
                    text: content.osdTitleText
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * content.uiScale
                    font.bold: true
                    color: Theme.foreground
                }

                Text {
                    visible: content.showBarFlag
                    text: Math.round(content.osdValueNum * 100) + "%"
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * content.uiScale
                    opacity: 0.6
                    color: Theme.foreground
                }
            }

            LevelBar {
                Layout.fillWidth: true
                Layout.preferredHeight: line ? implicitHeight : (thick ? 20 : 6) * content.uiScale
                visible: content.showBarFlag
                bold: false
                // On the panel's own color: the default track is that color.
                trackColor: Theme.backgroundAlt
                uiScale: content.uiScale
                value: content.osdMutedFlag ? 0 : content.osdValueNum
                muted: content.osdMutedFlag
                animated: true
            }

            Text {
                Layout.fillWidth: true
                visible: !content.showBarFlag && content.osdSubtitleText !== ""
                text: content.osdSubtitleText
                elide: Text.ElideRight
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * content.uiScale
                opacity: 0.65
                color: Theme.foreground
            }
        }
    }
}
