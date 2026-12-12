import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// Picks the color of the outlines out of the current palette. What is
// saved is the color's name, so it changes along with the theme.
RowLayout {
    id: root

    required property real uiScale

    // Palettes often repeat a color (the accent is usually one of the
    // numbered ones), so only the first of each is offered.
    readonly property var _names: {
        const seen = [];
        return Theme.outlineColors.filter(name => {
            if (name === "auto" || name === StyleSettings.outlineColor)
                return true;
            const value = String(Theme[name]);
            if (seen.includes(value))
                return false;
            seen.push(value);
            return true;
        });
    }

    opacity: enabled ? 1 : 0.4

    Text {
        Layout.fillWidth: true
        text: "Outline Color"
        color: Theme.foreground
        font.family: Theme.fontName
        font.pixelSize: Theme.fontBody * root.uiScale
    }

    Repeater {
        model: root._names

        // The ring shows the selected one, so it stays visible whatever
        // the color inside it.
        Rectangle {
            id: swatch
            required property string modelData
            readonly property bool isAuto: modelData === "auto"
            readonly property bool isSelected: StyleSettings.outlineColor === modelData

            Layout.preferredWidth: 28 * root.uiScale
            Layout.preferredHeight: 28 * root.uiScale
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: isSelected ? Theme.foreground : "transparent"
            scale: tap.pressed ? 0.9 : hover.hovered ? 1.1 : 1

            Behavior on scale {
                Anim {
                    type: Anim.FastEffects
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 18 * root.uiScale
                height: width
                radius: width / 2
                color: swatch.isAuto ? "transparent" : Theme[swatch.modelData]
                border.width: swatch.isAuto ? 1 : 0
                border.color: Theme.foregroundAlt

                LucideIcon {
                    anchors.centerIn: parent
                    visible: swatch.isAuto
                    icon: "sparkles"
                    size: 10 * root.uiScale
                    color: Theme.foreground
                }
            }

            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                id: tap
                onTapped: ThemeActions.setSetting("outlineColor", swatch.modelData, "shell")
            }
            StyledToolTip {
                visible: hover.hovered
                text: swatch.isAuto ? "From the theme" : swatch.modelData === "selected" ? "Accent" : swatch.modelData === "foreground" ? "Text" : "Color " + swatch.modelData.slice(5)
            }
        }
    }
}
