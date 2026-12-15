import QtQuick
import qs.core

// From the accent to Theme.accent2, for what is filled with the accent in
// the styles in two colors (see Styles.qml).
Gradient {
    property real alpha: 1

    orientation: Gradient.Horizontal
    GradientStop {
        position: 0
        color: Qt.alpha(Theme.selected, alpha)
    }
    GradientStop {
        position: 1
        color: Qt.alpha(Theme.accent2, alpha)
    }
}
