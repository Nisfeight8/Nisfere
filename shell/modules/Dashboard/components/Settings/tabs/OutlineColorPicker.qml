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

        ColorSwatch {
            required property string modelData
            readonly property bool isAuto: modelData === "auto"

            uiScale: root.uiScale
            swatch: isAuto ? "transparent" : Theme[modelData]
            icon: isAuto ? "sparkles" : ""
            selected: StyleSettings.outlineColor === modelData
            tooltipText: isAuto ? "From the theme" : modelData === "selected" ? "Accent" : modelData === "foreground" ? "Text" : "Color " + modelData.slice(5)
            onTapped: ThemeActions.setOutlineColor(modelData)
        }
    }
}
