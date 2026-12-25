import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

Item {
    id: root
    property real uiScale: 1.0

    readonly property var chroma: ThemeState.chromaSettings

    readonly property var algorithms: [
        {
            key: "median_cut",
            label: "Median Cut"
        },
        {
            key: "octree",
            label: "Octree"
        },
        {
            key: "kmeans",
            label: "K-Means"
        },
        {
            key: "histogram",
            label: "Histogram"
        },
    ]

    function _debouncedSet(key, value) {
        ThemeActions.setChromaSettingDebounced(key, value);
    }

    SettingsPage {
        anchors.fill: parent
        uiScale: root.uiScale

        Banner {
            uiScale: root.uiScale
            tone: Theme.selected
            icon: "info"
            dismissible: false
            text: "Used when the theme's colors come from a wallpaper"
            detail: "With a static theme, changes here are saved but show only once you switch to a wallpaper-based one."
        }

        SettingsSection {
            uiScale: root.uiScale
            title: "Algorithm"
            description: "How the colors are picked out of the wallpaper"

            ChoiceButtons {
                Layout.fillWidth: true
                uiScale: root.uiScale
                fill: true
                spacing: 8 * root.uiScale
                model: root.algorithms
                current: root.chroma.algorithm
                onChosen: key => ThemeActions.setChromaSetting("algorithm", key)
            }
        }

        SettingsSection {
            uiScale: root.uiScale
            title: "Colors"

            SettingSlider {
                id: saturationSlider
                uiScale: root.uiScale
                title: "Saturation"
                valueText: saturationSlider.current.toFixed(2)
                from: 0.0
                to: 2.5
                value: root.chroma.saturation ?? 1.3
                onMoved: root._debouncedSet("saturation", value)
            }
            SettingSlider {
                id: bgSaturationSlider
                uiScale: root.uiScale
                title: "Background Saturation"
                valueText: bgSaturationSlider.current.toFixed(2)
                from: 0.0
                to: 1.0
                value: root.chroma.bg_saturation ?? 0.08
                onMoved: root._debouncedSet("bg_saturation", value)
            }
            SettingSlider {
                id: contrastSlider
                uiScale: root.uiScale
                title: "Contrast"
                valueText: contrastSlider.current.toFixed(2)
                from: 0.5
                to: 2.0
                value: root.chroma.contrast ?? 1.0
                onMoved: root._debouncedSet("contrast", value)
            }
        }

        SettingsSection {
            uiScale: root.uiScale
            title: "Sampling"

            SettingSlider {
                id: resizeSlider
                uiScale: root.uiScale
                title: "Sample Resolution"
                description: "Higher is more accurate, but slower to extract"
                unit: "px"
                from: 50
                to: 500
                stepSize: 10
                value: root.chroma.resize_to ?? 200
                onMoved: root._debouncedSet("resize_to", Math.round(value))
            }
        }
    }
}
