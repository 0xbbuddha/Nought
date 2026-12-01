import QtQuick
import QtQuick.Layouts
import ".."
import "../components"
import "../services"

// A titled block in a settings page: a small tracked title with its red
// dot, then one card holding the block's rows, hairlines between them,
// the way Nothing OS groups its settings. Anything that is not a row (a
// picker, a note, a preview) sits inside the same card, padded.
ColumnLayout {
    id: root
    property string title: ""

    // Taken from the title rather than set at each call site. Kept for
    // search, which lists sections by icon; the card itself shows none.
    readonly property string icon: SettingsIndex.sectionIcon(root.title)
    default property alias content: inner.data

    Layout.fillWidth: true
    spacing: Theme.px(10)

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.px(4)
        spacing: Theme.px(8)
        visible: root.title !== ""

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Theme.px(5)
            implicitHeight: implicitWidth
            radius: implicitWidth / 2
            color: Theme.c.red
        }

        NLabel {
            text: root.title.toUpperCase().split("").join(" ")
            font.pixelSize: Theme.f.tiny
            font.letterSpacing: 0
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + Theme.px(28)
        radius: Theme.r.card
        color: Theme.c.surface2
        // A drawn panel gutter in manga, the quiet hairline elsewhere.
        border.width: Theme.manga ? Theme.px(2) : 1
        border.color: Theme.c.outline

        ColumnLayout {
            id: inner
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.px(14)
            spacing: Theme.px(8)
        }
    }
}
