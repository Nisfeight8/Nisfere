import QtQuick
import qs.services
import qs.core

SliderRow {
    activeIcon: "sun"

    value: BrightnessService.percentage
    visible: BrightnessService.isAvailable
    isMuteable: false

    onLiveValueMoved: newValue => BrightnessService.setPercentage(newValue)
}
