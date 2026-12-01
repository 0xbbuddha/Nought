import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

// Part of BarPreview.qml (the bar editor); its own file because the
// running shell refuses inline components on reload.
// A real-bar island: icons only, its radius scaled from the
// configured one, the slot a drag would land in opening up.
Rectangle {
    id: mi
    required property var editor
    required property string zone
    readonly property var ids: Config.barZone(mi.zone)
    visible: mi.ids.length > 0
    implicitWidth: miRow.implicitWidth + Theme.px(14)
    implicitHeight: Theme.px(24)
    radius: Math.min(Config.barRadius * height / Theme.z.bar, height / 2)
    color: Theme.c.surface2
    border.width: editor.hoverZone === mi.zone ? 1 : 0
    border.color: Theme.c.red
    anchors.verticalCenter: parent.verticalCenter

    Row {
        id: miRow
        anchors.centerIn: parent
        // Tight: the preview is a fraction of the screen wide, and at
        // full spacing a long right island ran over the centre one.
        spacing: Theme.px(6)
        Repeater {
            model: mi.ids
            NIcon {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                text: BarRegistry.icon(modelData)
                size: Theme.px(11)
                color: editor.dragId === modelData ? Theme.c.red : Theme.c.on
            }
        }
    }
}
