import QtQuick
import ".."

// A row's state as a small pill: outlined, or solid accent when lit
// (connected). Empty text, nothing at all.
Rectangle {
    id: root
    property string text: ""
    property bool lit: false

    visible: root.text !== ""
    implicitWidth: label.implicitWidth + Theme.px(16)
    implicitHeight: Theme.px(22)
    radius: height / 2
    color: root.lit ? Theme.c.red : "transparent"
    border.width: root.lit ? 0 : 1
    border.color: Theme.c.outline

    NLabel {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.lit ? Theme.c.onAccent : Theme.c.onDim
    }
}
