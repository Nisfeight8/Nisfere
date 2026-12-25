import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.services

BarWidget {
    id: kbWidget
    useGradient: true

    property bool popupOpened: false

    GridLayout {
        columns: kbWidget.vertical ? 1 : -1
        rowSpacing: 2
        columnSpacing: 6
        LucideIcon {
            Layout.alignment: Qt.AlignCenter
            size: kbWidget.iconSize
            color: Theme.selected
            icon: "keyboard"
        }
        Text {
            Layout.alignment: Qt.AlignCenter
            color: Theme.foreground
            font.family: Theme.fontName
            font.pixelSize: kbWidget.textSize
            text: KeyboardService.getShort(KeyboardService.currentLayout)
        }
    }

    HoverHandler {
        parent: kbWidget
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        parent: kbWidget
        onTapped: kbWidget.popupOpened = !kbWidget.popupOpened
    }

    BarPopup {
        id: kbPopup

        showPopup: kbWidget.popupOpened
        targetItem: kbWidget
        hostWindow: kbWidget.hostWindow
        ColumnLayout {
            spacing: 10 * kbPopup.uiScale

            RowLayout {
                Layout.fillWidth: true
                spacing: 8 * kbPopup.uiScale

                LucideIcon {
                    size: 20 * kbPopup.uiScale
                    color: Theme.selected
                    icon: "keyboard"
                }
                Text {
                    Layout.fillWidth: true
                    color: Theme.foreground
                    font.bold: true
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontTitle * kbPopup.uiScale
                    text: "Keyboard Layout"
                }
            }
            Rectangle {
                Layout.fillWidth: true
                color: Theme.backgroundAlt
                height: 1
                opacity: 0.8
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2 * kbPopup.uiScale

                Repeater {
                    model: KeyboardService.availableLayouts

                    delegate: MenuEntry {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        uiScale: kbPopup.uiScale
                        label: KeyboardService.getFull(modelData)
                        checked: KeyboardService.getShort(KeyboardService.currentLayout) === KeyboardService.getShort(modelData.toLowerCase())
                        trailingIcon: checked ? "check" : ""
                        onTapped: {
                            KeyboardService.changeLayout(index);
                            kbWidget.popupOpened = false;
                        }
                    }
                }
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }
}
