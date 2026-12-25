import QtQuick
import QtQuick.Layouts
import qs.core

// The commit message (a summary line and an optional description), Amend,
// Commit and Commit & Push. Ctrl+Enter commits, Ctrl+Shift+Enter commits
// and pushes. The text is kept per repo (GitService drafts).
Rectangle {
    id: root

    property real uiScale: 1.0
    property int stagedCount: 0
    property bool busy: false
    property bool committing: false
    property bool canPush: true
    property string pushLabel: "Commit & Push"
    property alias summary: summaryInput.text
    property alias description: descriptionInput.text
    property bool amend: false
    signal commitRequested(bool push)
    signal draftEdited
    // Esc, Tab and arrows the fields don't use go back to the panel.
    signal keyEscaped(var event)

    // Amend can keep the last message, and needs nothing staged.
    readonly property bool canCommit: !busy && (amend || (stagedCount > 0 && summary.trim() !== ""))
    readonly property bool hasFocus: summaryInput.activeFocus || descriptionInput.activeFocus

    function focusSummary() {
        summaryInput.forceActiveFocus();
    }
    function _commit(push) {
        if (root.canCommit && (!push || root.canPush))
            root.commitRequested(push);
    }
    function _keys(event) {
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
        if (enter && (event.modifiers & Qt.ControlModifier)) {
            root._commit(!!(event.modifiers & Qt.ShiftModifier));
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            root.keyEscaped(event);
            event.accepted = true;
        }
    }

    implicitHeight: column.implicitHeight + 20 * uiScale
    radius: Theme.radius
    color: Theme.cardColor
    border.width: Theme.widgetBorderWidth
    border.color: Theme.borderColor

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10 * root.uiScale
        spacing: 8 * root.uiScale

        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            FieldFrame {
                Layout.fillWidth: true
                Layout.preferredHeight: 32 * root.uiScale
                focused: summaryInput.activeFocus

                TextInput {
                    id: summaryInput
                    anchors.fill: parent
                    anchors.leftMargin: 10 * root.uiScale
                    anchors.rightMargin: counter.width + 16 * root.uiScale
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: Theme.foreground
                    selectionColor: Theme.selected
                    selectedTextColor: Theme.accentText
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody * root.uiScale
                    onTextEdited: root.draftEdited()
                    Keys.onPressed: event => {
                        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                        if (enter && !(event.modifiers & Qt.ControlModifier)) {
                            // Enter goes on to the description.
                            descriptionInput.forceActiveFocus();
                            event.accepted = true;
                        } else
                            root._keys(event);
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: summaryInput.text === ""
                        color: Theme.foregroundAlt
                        font: summaryInput.font
                        text: root.amend ? "Summary (empty keeps the last one)" : "Summary"
                    }
                }
                // Git's habit: a summary up to about 50 characters, 72 at most.
                Text {
                    id: counter
                    anchors.right: parent.right
                    anchors.rightMargin: 10 * root.uiScale
                    anchors.verticalCenter: parent.verticalCenter
                    visible: summaryInput.text.length > 0
                    color: summaryInput.text.length > 72 ? Theme.color1 : summaryInput.text.length > 50 ? Theme.color3 : Theme.foregroundAlt
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontCaption * 0.9 * root.uiScale
                    text: summaryInput.text.length + "/72"
                }
            }

            // Amend: a toggle chip.
            Rectangle {
                id: amendChip
                Layout.preferredHeight: 32 * root.uiScale
                Layout.preferredWidth: amendRow.implicitWidth + 20 * root.uiScale
                radius: Theme.radiusButton
                color: root.amend ? Qt.rgba(Theme.color3.r, Theme.color3.g, Theme.color3.b, Theme.enableWidgetBorders ? 0.14 : 0.24) : amendHover.hovered ? Theme.hoverFill(Theme.color3, Qt.rgba(Theme.color3.r, Theme.color3.g, Theme.color3.b, 0.10)) : Theme.buttonFill(Theme.selected, Theme.buttonColor)
                border.width: root.amend || amendHover.hovered ? Theme.hoverBorderWidth : Theme.widgetBorderWidth
                border.color: root.amend || amendHover.hovered ? Theme.color3 : Theme.borderColor

                RowLayout {
                    id: amendRow
                    anchors.centerIn: parent
                    spacing: 6 * root.uiScale
                    LucideIcon {
                        icon: root.amend ? "square-check" : "square"
                        size: 14 * root.uiScale
                        color: root.amend ? Theme.color3 : Theme.foreground
                    }
                    Text {
                        color: root.amend ? Theme.color3 : Theme.foreground
                        font.bold: root.amend
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        text: "Amend"
                    }
                }
                HoverHandler {
                    id: amendHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: root.amend = !root.amend
                }
                StyledToolTip {
                    visible: amendHover.hovered
                    text: "Change the last commit instead of making a new one"
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * root.uiScale

            FieldFrame {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(96 * root.uiScale, Math.max(56 * root.uiScale, descriptionInput.contentHeight + 16 * root.uiScale))
                focused: descriptionInput.activeFocus

                Flickable {
                    id: descriptionFlick
                    anchors.fill: parent
                    anchors.margins: 8 * root.uiScale
                    anchors.leftMargin: 10 * root.uiScale
                    clip: true
                    contentHeight: descriptionInput.contentHeight
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height

                    TextEdit {
                        id: descriptionInput
                        width: descriptionFlick.width
                        wrapMode: TextEdit.Wrap
                        color: Theme.foreground
                        selectionColor: Theme.selected
                        selectedTextColor: Theme.accentText
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption * root.uiScale
                        textFormat: TextEdit.PlainText
                        onTextChanged: if (activeFocus)
                            root.draftEdited()
                        // The caret stays in view.
                        onCursorRectangleChanged: {
                            const r = cursorRectangle;
                            if (r.y < descriptionFlick.contentY)
                                descriptionFlick.contentY = r.y;
                            else if (r.y + r.height > descriptionFlick.contentY + descriptionFlick.height)
                                descriptionFlick.contentY = r.y + r.height - descriptionFlick.height;
                        }
                        Keys.onPressed: event => root._keys(event)

                        Text {
                            visible: descriptionInput.text === ""
                            color: Theme.foregroundAlt
                            font: descriptionInput.font
                            text: "Description (optional)"
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignBottom
                spacing: 6 * root.uiScale

                TextButton {
                    Layout.fillWidth: true
                    uiScale: root.uiScale
                    variant: TextButton.Primary
                    tone: Theme.selected
                    icon: "git-commit-horizontal"
                    label: root.amend ? "Amend" : root.stagedCount > 0 ? "Commit " + root.stagedCount : "Commit"
                    enabled: root.canCommit
                    loading: root.committing
                    tooltipText: root.stagedCount === 0 && !root.amend ? "Stage something first" : "Ctrl+Enter"
                    onTapped: root._commit(false)
                }
                TextButton {
                    Layout.fillWidth: true
                    uiScale: root.uiScale
                    icon: "arrow-up-from-line"
                    label: root.pushLabel
                    enabled: root.canCommit && root.canPush
                    tooltipText: "Ctrl+Shift+Enter"
                    onTapped: root._commit(true)
                }
            }
        }
    }
}
