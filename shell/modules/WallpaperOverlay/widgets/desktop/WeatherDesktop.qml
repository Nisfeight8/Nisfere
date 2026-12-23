import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services

// The weather now. Large: also how it feels and the next days.
GlassCard {
    id: root

    property bool large: false

    strength: DesktopWidgets.cardStrength

    readonly property var _now: Icons.getWeatherInfo(WeatherService.weatherCode, WeatherService.isDay)
    readonly property real _pad: 16

    implicitWidth: large ? 340 : 230
    implicitHeight: content.implicitHeight + _pad * 2

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            LucideIcon {
                icon: root._now.icon
                color: root._now.color
                size: root.large ? 48 : 40
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    text: WeatherService.ready ? Math.round(WeatherService.temperature) + "°C" : "--°C"
                    color: Theme.foreground
                    font.family: Theme.fontName
                    font.pixelSize: root.large ? Theme.fontDisplay : Theme.fontHeading + 4
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: WeatherService.ready ? WeatherService.city : WeatherService.error !== "" ? "No weather" : "Loading..."
                    color: Theme.foreground
                    opacity: 0.7
                    elide: Text.ElideRight
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontBody
                }
            }

            Text {
                visible: root.large
                Layout.alignment: Qt.AlignTop
                text: WeatherService.ready ? WeatherService.description : ""
                color: Theme.foreground
                opacity: 0.7
                font.family: Theme.fontName
                font.pixelSize: Theme.fontBody
            }
        }

        // ── Large: details and the next days ──────────────────────
        RowLayout {
            visible: root.large && WeatherService.ready
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [
                    {
                        icon: "thermometer",
                        text: Math.round(WeatherService.feelsLike) + "°C"
                    },
                    {
                        icon: "droplets",
                        text: WeatherService.humidity + "%"
                    },
                    {
                        icon: "wind",
                        text: Math.round(WeatherService.windSpeed) + " km/h"
                    }
                ]

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    // Thirds: a layout is never wider than what is in it
                    // can be, so the text fills.
                    Layout.preferredWidth: 1
                    spacing: 6

                    LucideIcon {
                        icon: modelData.icon
                        color: Theme.selected
                        size: 16
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: modelData.text
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontBody
                    }
                }
            }
        }

        Rectangle {
            visible: root.large && WeatherService.dailyForecast.length > 1
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.foreground
            opacity: 0.1
        }

        RowLayout {
            visible: root.large && WeatherService.dailyForecast.length > 1
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                // Today is above already.
                model: WeatherService.dailyForecast.slice(1, 5)

                ColumnLayout {
                    id: day
                    required property var modelData
                    readonly property var _visuals: Icons.getWeatherInfo(modelData.weatherCode, true)
                    // Equal columns over the whole width: the texts fill,
                    // or the column could not grow.
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 4

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        // Midday, so that no time zone moves it to another day.
                        text: Qt.formatDate(new Date(day.modelData.date + "T12:00:00"), "ddd")
                        color: Theme.foreground
                        opacity: 0.7
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption
                    }
                    LucideIcon {
                        Layout.alignment: Qt.AlignHCenter
                        icon: day._visuals.icon
                        color: day._visuals.color
                        size: 22
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: day.modelData.maxTempC + "° " + day.modelData.minTempC + "°"
                        color: Theme.foreground
                        font.family: Theme.fontName
                        font.pixelSize: Theme.fontCaption
                    }
                }
            }
        }
    }
}
