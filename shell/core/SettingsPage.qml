import QtQuick
import QtQuick.Layouts
import qs.core

// A settings tab: its sections one under the other, scrolling when they
// don't fit, with room on the right for the scroll bar.
CustomScrollView {
    id: root

    default property alias sections: column.data
    property real spacing: 12 * uiScale

    Item {
        width: root.width
        implicitHeight: column.implicitHeight + 12 * root.uiScale

        ColumnLayout {
            id: column
            width: parent.width - 12 * root.uiScale
            spacing: root.spacing
        }
    }
}
