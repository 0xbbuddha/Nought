import QtQuick
import ".."

// The keyboard's mark: a red ring just outside whatever has the focus.
// Placed inside a control; only shows while that control has it.
Rectangle {
    property real gap: Theme.px(3)
    property real round: parent ? (parent.radius ?? parent.height / 2) : 0
    anchors.fill: parent
    anchors.margins: -gap
    radius: round + gap
    color: "transparent"
    border.width: Theme.px(2)
    border.color: Theme.c.red
    visible: parent ? parent.activeFocus : false
    z: 100
}
