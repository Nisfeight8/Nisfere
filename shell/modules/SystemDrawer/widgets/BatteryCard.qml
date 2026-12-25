import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import qs.core
import qs.services

Item {
    id: batteryCard
    property real uiScale: 1.0

    Layout.fillWidth: true
    implicitWidth: batteryRow.implicitWidth
    implicitHeight: batteryRow.implicitHeight + (_tank ? 24 * uiScale : 0)
    visible: BatteryService.hasBattery

    readonly property color _color: (BatteryService.percentage <= 20 && !BatteryService.isCharging) ? Theme.color1 : Theme.selected
    // In Material, the whole card fills up like a tank, with a wave on
    // its edge that flows while it charges, instead of a line.
    readonly property bool _tank: Theme.style.meter === "wavy" // style-check: ok which drawing, not how it looks

    Item {
        id: tank
        anchors.fill: parent
        visible: batteryCard._tank
        layer.enabled: visible
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: tank.width
                height: tank.height
                radius: Theme.radius
            }
        }

        property real level: Math.max(0, Math.min(1, BatteryService.percentage / 100))
        readonly property real amplitude: 4 * batteryCard.uiScale
        readonly property real wavelength: 26 * batteryCard.uiScale
        property real phase: 0

        Behavior on level {
            Anim {
                type: Anim.DefaultEffects
            }
        }
        NumberAnimation on phase {
            running: tank.visible && BatteryService.isCharging
            from: 0
            to: 2 * Math.PI
            duration: 1800
            loops: Animation.Infinite
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.backgroundAlt
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Qt.rgba(batteryCard._color.r, batteryCard._color.g, batteryCard._color.b, 0.35)
                strokeColor: "transparent"
                PathSvg {
                    path: {
                        const w = tank.width;
                        const h = tank.height;
                        const edge = tank.level * w;
                        let d = "M 0 0";
                        for (let y = 0; y <= h; y += 3) {
                            const x = Math.min(w, edge + tank.amplitude * Math.sin(y / tank.wavelength * 2 * Math.PI + tank.phase));
                            d += ` L ${x.toFixed(2)} ${y}`;
                        }
                        return d + ` L 0 ${h} Z`;
                    }
                }
            }
        }
    }

    RowLayout {
        id: batteryRow
        width: parent.width - (30 * batteryCard.uiScale)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        spacing: 15 * batteryCard.uiScale

        LucideIcon {
            Layout.alignment: Qt.AlignVCenter
            color: (BatteryService.percentage <= 15 && !BatteryService.isCharging) ? Theme.color1 : Theme.foreground
            size: 34 * batteryCard.uiScale
            icon: Icons.getBatteryIcon(BatteryService.percentage, BatteryService.isCharging)

            Behavior on color {
                AnimColor {
                    type: Anim.FastEffects
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6 * batteryCard.uiScale

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    color: Theme.foreground
                    font.bold: true
                    font.pixelSize: Theme.fontTitle * batteryCard.uiScale
                    text: "Battery"
                }
                Text {
                    color: Theme.foreground
                    font.bold: true
                    text: BatteryService.percentage + "%"
                    font.pixelSize: (batteryCard._tank ? Theme.fontHeading * 1.4 : Theme.fontTitle) * batteryCard.uiScale
                }
            }

            // Drawn the way the style draws values; a wave flows while it
            // charges.
            ProgressLine {
                Layout.fillWidth: true
                visible: !batteryCard._tank
                uiScale: batteryCard.uiScale
                thickness: 6 * batteryCard.uiScale
                value: BatteryService.percentage / 100
                color: (BatteryService.percentage <= 20 && !BatteryService.isCharging) ? Theme.color1 : Theme.selected
                trackColor: Theme.backgroundAlt
                moving: BatteryService.isCharging

                Behavior on value {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
                Behavior on color {
                    AnimColor {
                        type: Anim.FastEffects
                    }
                }
            }

            Text {
                color: Theme.foreground
                font.pixelSize: Theme.fontCaption * batteryCard.uiScale
                opacity: 0.6
                text: BatteryService.timeText
            }
        }
    }
}
