import QtQuick
import ".."
import "reveal.js" as Reveal

// The settings switch, as Nothing draws one: a pill track with a dot
// that travels, red once on. Off, the track is outlined and holds two
// ghost dots where the knob will go, so even at rest it reads as part of
// the dot language rather than a generic toggle.
//
// `count`, `dot` and `gap` are kept for callers that still pass them;
// the shape no longer depends on them.
Item {
    id: root

    property bool checked: false
    property int count: 4
    property real dot: Theme.px(4)
    property real gap: Theme.px(4)
    signal toggled(bool value)

    implicitWidth: Theme.px(44)
    implicitHeight: Theme.px(24)

    // Tab reaches it; Space or Enter flips it.
    activeFocusOnTab: true
    Keys.onSpacePressed: root.toggled(!root.checked)
    Keys.onReturnPressed: root.toggled(!root.checked)
    onActiveFocusChanged: if (activeFocus) Reveal.into(root)
    FocusRing { round: root.height / 2 }

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.c.red : Theme.c.surface3
        border.width: root.checked ? 0 : 1
        border.color: Theme.c.outline
        Behavior on color { ColorAnimation { duration: Theme.med } }

        // Ghost dots on the far side, only while off.
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: Theme.px(8)
            spacing: Theme.px(3)
            opacity: root.checked ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Repeater {
                model: 2
                Rectangle {
                    width: Theme.px(3); height: width; radius: width / 2
                    color: Theme.c.onFaint
                }
            }
        }

        Rectangle {
            id: knob
            width: parent.height - Theme.px(8)
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? parent.width - width - Theme.px(4) : Theme.px(4)
            color: root.checked ? Theme.c.onAccent : Theme.c.onDim
            Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Behavior on color { ColorAnimation { duration: Theme.med } }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -Theme.px(4)
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
