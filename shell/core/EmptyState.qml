import QtQuick
import QtQuick.Layouts
import qs.core

// Centered icon + title + optional hint, for a list with nothing in it,
// a feature that is off, or content that is still loading.
//
//   EmptyState {
//       anchors.centerIn: parent
//       visible: list.count === 0
//       icon: "inbox"
//       title: "No images"
//       hint: "Pulled and built images show up here"
//   }
//
// The implicit height includes some padding, so it can also be placed in
// a layout as is.
Item {
    id: root

    property real uiScale: 1.0
    property string icon: "inbox"
    property string title: ""
    property string hint: ""
    property bool loading: false // spinner instead of the icon, no hint

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight + 32 * uiScale

    ColumnLayout {
        id: content
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width)
        spacing: 4 * root.uiScale

        LucideIcon {
            id: iconItem
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 6 * root.uiScale
            icon: root.loading ? "loader-circle" : root.icon
            size: 36 * root.uiScale
            color: Theme.foreground
            opacity: 0.35

            NumberAnimation {
                target: iconItem
                property: "rotation"
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                running: root.loading && root.visible
                onRunningChanged: {
                    if (!running)
                        iconItem.rotation = 0;
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: root.title
            color: Theme.foreground
            opacity: 0.7
            font.family: Theme.fontName
            font.pixelSize: Theme.fontBody * root.uiScale
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
        Text {
            Layout.fillWidth: true
            visible: text !== "" && !root.loading
            text: root.hint
            color: Theme.foreground
            opacity: 0.45
            font.family: Theme.fontName
            font.pixelSize: Theme.fontCaption * root.uiScale
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
    }
}
