import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

// Part of BarPreview.qml (the bar editor); its own file because the
// running shell refuses inline components on reload.
Rectangle {
    id: zoneBox
    required property var editor
    required property string zoneName
    required property string title
    readonly property var ids: Config.barZone(zoneBox.zoneName)
    readonly property bool hot: editor.hoverZone === zoneBox.zoneName
    property alias chips: rep
    property alias flowArea: flow
    // Index the drop would land on right now, -1 when not over here.
    readonly property int target: zoneBox.hot ? editor.indexForDrop(zoneBox.zoneName) : -1

    Layout.fillWidth: true
    Layout.preferredWidth: 1   // three equal shares
    Layout.alignment: Qt.AlignTop
    implicitHeight: Math.max(Theme.px(132), head.height + flow.implicitHeight + Theme.px(34))
    radius: Theme.r.chip
    color: zoneBox.hot ? Theme.c.surface3 : Theme.c.surface
    border.width: zoneBox.hot ? 2 : 1
    border.color: zoneBox.hot ? Theme.c.red : Theme.c.outline
    Behavior on color { ColorAnimation { duration: Theme.fast } }

    RowLayout {
        id: head
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.px(12)
        NLabel { Layout.fillWidth: true; text: zoneBox.title.split("").join(" ") }
        NLabel { text: String(zoneBox.ids.length); color: Theme.c.red }
    }

    Flow {
        id: flow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.margins: Theme.px(12)
        spacing: Theme.px(8)

        Repeater {
            id: rep
            model: zoneBox.ids
            BarChip {
                editor: zoneBox.editor
                required property string modelData
                required property int index
                itemId: modelData
                zone: zoneBox.zoneName
                markBefore: zoneBox.target === index && editor.dragId !== modelData
            }
        }
    }

    // Landing at the very end gets its rule after the last chip.
    Rectangle {
        readonly property var last: rep.count > 0 ? rep.itemAt(rep.count - 1) : null
        visible: zoneBox.target >= 0 && zoneBox.target === rep.count && last !== null
        x: flow.x + (last ? last.x + last.width + Theme.px(4) : 0)
        y: flow.y + (last ? last.y - Theme.px(2) : 0)
        width: Theme.px(2)
        height: editor.chipH + Theme.px(4)
        radius: 1
        color: Theme.c.red
    }

    NText {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: Theme.px(10)
        visible: zoneBox.ids.length === 0
        text: zoneBox.hot ? "Drop here" : "Empty"
        color: zoneBox.hot ? Theme.c.red : Theme.c.onFaint
        font.pixelSize: Theme.f.small
    }
}
