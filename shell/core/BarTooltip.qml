import QtQuick
import Quickshell
import qs.core

// Tooltip for items INSIDE the bar. Unlike StyledToolTip (which works
// fine in Drawers), the bar's own hosting window (now ScreenBorder,
// previously its own small PanelWindow) needs a genuinely separate
// PopupWindow surface to paint "below the bar" outside its own bounds.
//
// anchor.window uses targetItem's QsWindow.window — Quickshell's OWN
// attached property (not standard Qt's `Window.window`, which returns
// a generic Qt window proxy that Quickshell's anchor system doesn't
// accept — that was the "ProxiedWindow... which is not a quickshell
// window" warning from the first attempted fix). QsWindow.window gives
// the actual Quickshell window instance ultimately hosting this Item,
// rather than a hardcoded id reference like the old `myBar` (which
// broke once Bar.qml became a plain Item, no longer its own window,
// hosted inside ScreenBorder instead).
PopupWindow {
    id: root

    property string text: ""
    property real uiScale: Theme.scaleFor(QsWindow.window?.screen)
    required property bool showPopup
    required property Item targetItem

    // Centered on the item. mapToItem() isn't reactive, so it is asked again
    // every time the tooltip shows.
    readonly property point _target: {
        showPopup;
        const p = targetItem.mapToItem(null, (targetItem.width - implicitWidth) / 2, (targetItem.height - implicitHeight) / 2);
        return Qt.point(Math.round(p.x), Math.round(p.y)); // see PopupContainer
    }
    readonly property var _window: targetItem.QsWindow.window
    readonly property real _barHeight: Theme.scaledBarHeight(_window?.screen)
    anchor.rect.x: {
        if (!Theme.barVertical)
            return Math.max(8, _target.x);
        return Theme.barEdge === Qt.RightEdge ? (_window?.width ?? 0) - _barHeight - implicitWidth : _barHeight;
    }
    anchor.rect.y: {
        if (Theme.barVertical)
            return Math.max(8, Math.min(_target.y, (_window?.height ?? 0) - implicitHeight - 8));
        return Theme.barEdge === Qt.BottomEdge ? (_window?.height ?? 0) - _barHeight - implicitHeight : _barHeight;
    }
    anchor.window: _window

    color: "transparent"
    implicitWidth: container.implicitWidth
    implicitHeight: container.implicitHeight
    visible: showPopup || container.opacity > 0

    PopupContainer {
        id: container
        uiScale: root.uiScale
        opacity: root.showPopup ? 1 : 0
        // Comes from the side of the bar.
        readonly property real _away: root.showPopup ? 0 : 10
        x: Theme.barEdge === Qt.LeftEdge ? -_away : Theme.barEdge === Qt.RightEdge ? _away : 0
        y: Theme.barEdge === Qt.TopEdge ? -_away : Theme.barEdge === Qt.BottomEdge ? _away : 0

        Text {
            text: root.text
            color: Theme.selected
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.NoWrap
        }
    }
}
