import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

// One or more MPRIS sources, each with its own pause.
NCard {
    id: root
    color: Theme.c.surface2
    radius: Theme.r.chip
    implicitHeight: col.implicitHeight + Theme.px(18)
    clip: true

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.px(9)
        spacing: Theme.px(8)

        // Empty, it is one quiet line, not a tall blank card.
        RowLayout {
            visible: (Player.players ?? []).length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.px(30)
            spacing: Theme.px(10)
            Rectangle {
                implicitWidth: Theme.px(28); implicitHeight: implicitWidth
                radius: Theme.px(8)
                color: Theme.c.surface3
                NIcon { anchors.centerIn: parent; text: "󰝚"; size: Theme.z.iconM; color: Theme.c.onFaint }
            }
            NText {
                Layout.fillWidth: true
                text: "Nothing is playing"
                color: Theme.c.onDim
                font.pixelSize: Theme.f.body
            }
        }

        Repeater {
            model: Player.players ?? []

            PlayerRow {
                required property var modelData
                player: modelData
                Layout.fillWidth: true
            }
        }
    }
}
