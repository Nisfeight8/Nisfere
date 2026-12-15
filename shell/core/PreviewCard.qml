import QtQuick
import QtQuick.Layouts
import qs.core

// Something to pick by how it looks: a small drawing (the content) with
// its name below.
Item {
    id: root

    default property alias drawing: drawingArea.data
    property string label: ""
    property string hint: ""
    required property bool selected
    // Where the arrow keys are, in a list that has them.
    property bool highlighted: false
    property bool showHint: true
    required property real uiScale
    // Buttons on top of the card, if it has any: clicks on and right around
    // them are not for the card.
    property Item controls: null

    signal tapped

    function _onControls(position) {
        if (!controls)
            return false;
        const at = root.mapToItem(controls, position);
        const around = 6 * uiScale;
        return at.x >= -around && at.y >= -around && at.x <= controls.width + around && at.y <= controls.height + around;
    }

    implicitWidth: 200 * uiScale
    implicitHeight: 150 * uiScale
    scale: tap.pressed ? 0.98 : 1

    Behavior on scale {
        Anim {
            type: Anim.Press
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMedium
        // Thick outlines look the same under the pointer, so there the fill
        // and the shadow have to show it.
        readonly property bool _bold: Theme.style.lineWidth > 1
        color: {
            if (_bold && hover.hovered)
                return Theme.tint(Theme.background, Theme.selected, 0.28);
            if (root.selected || !(hover.hovered || root.highlighted))
                return Theme.background;
            return _bold ? Theme.tint(Theme.background, Theme.selected, 0.1) : Theme.tint(Theme.background, Theme.foreground, 0.05);
        }
        border.width: Theme.style.lineWidth + (root.selected ? 1 : 0)
        border.color: root.selected ? Theme.selected : root.highlighted ? Theme.tint(Theme.borderColor, Theme.foreground, 0.6) : Theme.borderColor

        HardShadow {
            visible: Theme.hardShadow > 0 && hover.hovered
            radius: parent.radius
        }

        Behavior on color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
        Behavior on border.color {
            AnimColor {
                type: Anim.FastEffects
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12 * root.uiScale
        spacing: 8 * root.uiScale

        Item {
            id: drawingArea
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6 * root.uiScale

            Text {
                Layout.fillWidth: true
                text: root.label
                color: root.selected ? Theme.selected : Theme.foreground
                elide: Text.ElideRight
                font.bold: true
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody * root.uiScale
            }
            LucideIcon {
                icon: "check"
                size: 14 * root.uiScale
                color: Theme.selected
                visible: root.selected
            }
        }
        Text {
            Layout.fillWidth: true
            visible: root.showHint
            text: root.hint
            color: Theme.foreground
            elide: Text.ElideRight
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            opacity: 0.5
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        // By position: a button can be disabled or gone by the time its click
        // gets here, so its hover state says nothing.
        onTapped: eventPoint => {
            if (!root._onControls(eventPoint.position))
                root.tapped();
        }
    }
}
