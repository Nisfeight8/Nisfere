pragma Singleton
import Quickshell

// The shell's visual styles. Everything that makes one look different
// from another is here: to add a style, add it below. Widgets read these
// through Theme, never directly.
//
// radius, outline, opacity and windows are only starting points. The user can
// change them in the settings, and each style remembers its own.
Singleton {
    readonly property var presets: ({
            glass: {
                label: "Glass",
                hint: "See-through cards with a soft gradient",
                radius: 20,
                outline: true,
                // How solid the panels themselves are. Below 1 the desktop
                // shows through, blurred (see ThemeActions.setOpacity).
                opacity: 1,
                // How much stronger than the theme's own border color.
                outlineStrength: 0,
                // Cards: how solid they are, how much of the accent they
                // take, and whether it is a gradient or the same all over.
                cardOpacity: 0.65,
                cardTint: 0.06,
                cardGradient: true,
                // Active controls: filled with the accent, or with an
                // accent outline. With neither, only their icon shows it.
                filledControls: false,
                activeOutline: false,
                // Buttons: a solid color that changes under the pointer,
                // by how much of the accent each one takes. Without it,
                // they turn see-through. hoverOutline adds an accent one.
                solidButtons: false,
                buttonTint: 0,
                hoverTint: 0,
                hoverOutline: true,
                // Buttons are always round at the ends.
                pillButtons: false,
                // Thick sliders with an upright handle (SliderTrack).
                thickSliders: false,
                // Motion: how long everything takes next to the normal,
                // how much it overshoots ("none", "some" or "lots"), and
                // the curve panels open with. How windows move is in
                // dots/hypr/modules/animations.lua.
                motion: {
                    duration: 1,
                    bounce: "some",
                    open: [0.38, 1, 0.22, 1, 1, 1]
                },
                // What Hyprland's own settings are set to along with the
                // style (see ThemeActions.setStyle).
                windows: {
                    windowBorderSize: 2,
                    windowGapsIn: 6,
                    windowGapsOut: 10,
                    shadowEnabled: true,
                    shadowRange: 15
                }
            },
            material: {
                label: "Material",
                hint: "Solid colors and round shapes",
                radius: 28,
                outline: false,
                opacity: 1,
                outlineStrength: 0,
                cardOpacity: 0.6,
                cardTint: 0.09,
                cardGradient: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.16,
                hoverTint: 0.34,
                hoverOutline: false,
                pillButtons: true,
                thickSliders: true,
                motion: {
                    duration: 1.1,
                    bounce: "lots",
                    open: [0.05, 0.7, 0.1, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 0,
                    windowGapsIn: 6,
                    windowGapsOut: 12,
                    shadowEnabled: true,
                    shadowRange: 25
                }
            },
            minimal: {
                label: "Minimal",
                hint: "Quiet cards and small corners",
                radius: 10,
                outline: true,
                opacity: 1,
                outlineStrength: 0,
                cardOpacity: 0.35,
                cardTint: 0,
                cardGradient: false,
                filledControls: false,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.05,
                hoverTint: 0.18,
                hoverOutline: false,
                pillButtons: false,
                thickSliders: false,
                motion: {
                    duration: 0.6,
                    bounce: "none",
                    open: [0.2, 0.8, 0.2, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 1,
                    windowGapsIn: 4,
                    windowGapsOut: 6,
                    shadowEnabled: false,
                    shadowRange: 15
                }
            },
            outline: {
                label: "Outline",
                hint: "Only lines, no fills",
                radius: 14,
                outline: true,
                opacity: 1,
                outlineStrength: 0.22,
                cardOpacity: 0,
                cardTint: 0,
                cardGradient: false,
                filledControls: false,
                activeOutline: true,
                solidButtons: true,
                buttonTint: 0,
                hoverTint: 0.1,
                hoverOutline: true,
                pillButtons: false,
                thickSliders: false,
                motion: {
                    duration: 0.8,
                    bounce: "none",
                    open: [0.2, 0.9, 0.2, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 2,
                    windowGapsIn: 6,
                    windowGapsOut: 12,
                    shadowEnabled: false,
                    shadowRange: 15
                }
            },
            frosted: {
                label: "Frosted",
                hint: "The desktop shows through, blurred",
                radius: 22,
                outline: true,
                opacity: 0.55,
                outlineStrength: 0.15,
                cardOpacity: 0.6,
                cardTint: 0.06,
                cardGradient: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.1,
                hoverTint: 0.3,
                hoverOutline: false,
                pillButtons: false,
                thickSliders: false,
                motion: {
                    duration: 1.35,
                    bounce: "none",
                    open: [0.25, 0.8, 0.2, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 1,
                    windowGapsIn: 8,
                    windowGapsOut: 14,
                    shadowEnabled: true,
                    shadowRange: 25
                }
            }
        })

    readonly property var names: Object.keys(presets)
    readonly property string fallback: "glass"

    function get(name) {
        return presets[name] ?? presets[fallback];
    }
}
