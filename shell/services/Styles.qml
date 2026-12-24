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
                // The font, while the user lets it follow the style (see
                // ThemeActions.styleFont). One with Greek, in Arch's repos.
                font: "Inter",
                radius: 20,
                outline: true,
                // How solid the panels themselves are. Below 1 the desktop
                // shows through, blurred (see ThemeActions.setOpacity).
                opacity: 1,
                // How much stronger than the theme's own border color.
                outlineStrength: 0,
                // How much of the accent it takes.
                outlineAccent: 0,
                // How thick it is, in pixels.
                lineWidth: 1,
                // A solid copy behind cards and floating panels, this many
                // pixels down and to the right. 0 is no shadow.
                hardShadow: 0,
                // How far the light of panels and active controls reaches,
                // in pixels. 0 is no light.
                glow: 0,
                // How far the soft shadow under panels and cards reaches, in
                // pixels. 0 is none. With glow, the glow wins.
                softShadow: 0,
                // Cards: how solid they are, how much of the accent they
                // take, and whether it is a gradient or the same all over.
                cardOpacity: 0.65,
                cardTint: 0.06,
                cardGradient: true,
                // Cards and filled controls go from the accent to a second
                // color of the scheme (Theme.accent2).
                twoTone: false,
                // Cards lighter than the panel under them, like sheets on it.
                raisedCards: false,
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
                // What is round in the other styles (switches, active
                // controls) gets the corners of the cards.
                squareControls: false,
                // Thick sliders with an upright handle (SliderTrack).
                thickSliders: false,
                // How gauges and progress lines draw a value: "ring" (round,
                // smooth), "thin" (a hairline), "frosted" (thick, see-through,
                // with light edges), "outlined" (a fill inside an outline),
                // "glow" (lit marks with a glow), "gradient" (in the two
                // colors of the style), "sketch" (an ink stroke over a
                // pencil line), "wavy"
                // (a wave, as in Material 3), "text" (block characters) or
                // "segments" (chunky outlined pieces). See MeterRing and
                // ProgressLine.
                meter: "ring",
                // Search fields like a command line: a prompt and a block
                // cursor.
                consoleInput: false,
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
                    shadowRange: 15,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            material: {
                label: "Material",
                hint: "Solid colors and round shapes",
                font: "Roboto",
                radius: 28,
                outline: false,
                opacity: 1,
                outlineStrength: 0,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 0,
                cardOpacity: 0.6,
                cardTint: 0.09,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.16,
                hoverTint: 0.34,
                hoverOutline: false,
                pillButtons: true,
                squareControls: false,
                thickSliders: true,
                meter: "wavy",
                consoleInput: false,
                motion: {
                    duration: 1.1,
                    bounce: "lots",
                    open: [0.25, 0.9, 0.3, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 0,
                    windowGapsIn: 6,
                    windowGapsOut: 12,
                    shadowEnabled: true,
                    shadowRange: 25,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            minimal: {
                label: "Minimal",
                hint: "Quiet cards and small corners",
                font: "IBM Plex Sans",
                radius: 10,
                outline: true,
                opacity: 1,
                outlineStrength: 0,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 0,
                cardOpacity: 0.35,
                cardTint: 0,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: false,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.05,
                hoverTint: 0.18,
                hoverOutline: false,
                pillButtons: false,
                squareControls: false,
                thickSliders: false,
                meter: "thin",
                consoleInput: false,
                motion: {
                    duration: 0.7,
                    bounce: "none",
                    open: [0.25, 0.9, 0.3, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 1,
                    windowGapsIn: 4,
                    windowGapsOut: 6,
                    shadowEnabled: false,
                    shadowRange: 15,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            outline: {
                label: "Outline",
                hint: "Only lines, no fills",
                font: "IBM Plex Sans",
                radius: 14,
                outline: true,
                opacity: 1,
                outlineStrength: 0.22,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 0,
                cardOpacity: 0,
                cardTint: 0,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: false,
                activeOutline: true,
                solidButtons: true,
                buttonTint: 0,
                hoverTint: 0.1,
                hoverOutline: true,
                pillButtons: false,
                squareControls: false,
                thickSliders: false,
                meter: "outlined",
                consoleInput: false,
                motion: {
                    duration: 0.9,
                    bounce: "none",
                    open: [0.2, 0.9, 0.2, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 2,
                    windowGapsIn: 6,
                    windowGapsOut: 12,
                    shadowEnabled: false,
                    shadowRange: 15,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            frosted: {
                label: "Frosted",
                hint: "The desktop shows through, blurred",
                font: "Inter",
                radius: 22,
                outline: true,
                opacity: 0.55,
                outlineStrength: 0.15,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 0,
                cardOpacity: 0.6,
                cardTint: 0.06,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.1,
                hoverTint: 0.3,
                hoverOutline: false,
                pillButtons: false,
                squareControls: false,
                thickSliders: false,
                meter: "frosted",
                consoleInput: false,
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
                    shadowRange: 25,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            manga: {
                label: "Manga",
                hint: "Thick ink lines and hard shadows",
                font: "Noto Nerd Font",
                radius: 4,
                outline: true,
                opacity: 1,
                outlineStrength: 0.85,
                outlineAccent: 0,
                lineWidth: 3,
                hardShadow: 5,
                glow: 0,
                softShadow: 0,
                cardOpacity: 1,
                cardTint: 0,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0,
                hoverTint: 0.3,
                hoverOutline: false,
                pillButtons: false,
                squareControls: true,
                thickSliders: false,
                meter: "segments",
                consoleInput: false,
                motion: {
                    duration: 0.7,
                    bounce: "none",
                    open: [0.25, 0.9, 0.3, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 3,
                    windowGapsIn: 7,
                    windowGapsOut: 14,
                    shadowEnabled: true,
                    shadowRange: 15,
                    shadowOffset: 7,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            neon: {
                label: "Neon",
                hint: "Lines that glow in the accent color",
                font: "Fira Sans",
                radius: 14,
                outline: true,
                opacity: 1,
                outlineStrength: 0,
                outlineAccent: 0.6,
                lineWidth: 2,
                hardShadow: 0,
                glow: 14,
                softShadow: 0,
                cardOpacity: 1,
                cardTint: 0.06,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: false,
                activeOutline: true,
                solidButtons: true,
                buttonTint: 0.04,
                hoverTint: 0.2,
                hoverOutline: true,
                pillButtons: false,
                squareControls: false,
                thickSliders: false,
                meter: "glow",
                consoleInput: false,
                motion: {
                    duration: 0.95,
                    bounce: "some",
                    open: [0.16, 1, 0.3, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 2,
                    windowGapsIn: 8,
                    windowGapsOut: 18,
                    shadowEnabled: false,
                    shadowRange: 15,
                    shadowOffset: 0,
                    windowGlow: 18,
                    windowBorderGradient: false
                }
            },
            terminal: {
                label: "Terminal",
                hint: "Square, flat and quick, like a console",
                font: "JetBrainsMono Nerd Font",
                radius: 0,
                outline: true,
                opacity: 1,
                outlineStrength: 0.12,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 0,
                cardOpacity: 0.3,
                cardTint: 0,
                cardGradient: false,
                twoTone: false,
                raisedCards: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0,
                hoverTint: 0.22,
                hoverOutline: false,
                pillButtons: false,
                squareControls: true,
                thickSliders: false,
                meter: "text",
                consoleInput: true,
                motion: {
                    duration: 0.6,
                    bounce: "none",
                    open: [0.25, 0.9, 0.3, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 1,
                    windowGapsIn: 3,
                    windowGapsOut: 6,
                    shadowEnabled: false,
                    shadowRange: 15,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            },
            aurora: {
                label: "Aurora",
                hint: "Soft shapes in two colors of the scheme",
                font: "Ubuntu",
                radius: 26,
                outline: false,
                opacity: 1,
                outlineStrength: 0,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 0,
                cardOpacity: 0.8,
                cardTint: 0.14,
                cardGradient: false,
                twoTone: true,
                raisedCards: false,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.12,
                hoverTint: 0.3,
                hoverOutline: false,
                pillButtons: true,
                squareControls: false,
                thickSliders: false,
                meter: "gradient",
                consoleInput: false,
                motion: {
                    duration: 1.15,
                    bounce: "some",
                    open: [0.16, 1, 0.3, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 3,
                    windowGapsIn: 8,
                    windowGapsOut: 16,
                    shadowEnabled: true,
                    shadowRange: 30,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: true
                }
            },
            paper: {
                label: "Paper",
                hint: "No lines, sheets with a soft shadow",
                font: "Noto Serif",
                radius: 10,
                outline: false,
                opacity: 1,
                outlineStrength: 0,
                outlineAccent: 0,
                lineWidth: 1,
                hardShadow: 0,
                glow: 0,
                softShadow: 14,
                cardOpacity: 1,
                cardTint: 0,
                cardGradient: false,
                twoTone: false,
                raisedCards: true,
                filledControls: true,
                activeOutline: false,
                solidButtons: true,
                buttonTint: 0.06,
                hoverTint: 0.14,
                hoverOutline: false,
                pillButtons: false,
                squareControls: false,
                thickSliders: false,
                meter: "sketch",
                consoleInput: false,
                motion: {
                    duration: 0.9,
                    bounce: "none",
                    open: [0.2, 0.8, 0.2, 1, 1, 1]
                },
                windows: {
                    windowBorderSize: 0,
                    windowGapsIn: 10,
                    windowGapsOut: 20,
                    shadowEnabled: true,
                    shadowRange: 22,
                    shadowOffset: 0,
                    windowGlow: 0,
                    windowBorderGradient: false
                }
            }
        })

    readonly property var names: Object.keys(presets)
    readonly property string fallback: "glass"

    function get(name) {
        return presets[name] ?? presets[fallback];
    }
}
