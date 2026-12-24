import QtQuick

import qs.core
import qs.services

// Holds the idle lock, screen off and suspend back (see IdleService).
ControlButton {
    iconText: "coffee"
    isActive: IdleService.keepAwake
    subtitle: isActive ? "Stays on" : "Off"
    title: "Keep Awake"

    onClicked: IdleService.toggleKeepAwake()
}
