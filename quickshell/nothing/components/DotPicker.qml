import QtQuick
import QtQuick.Layouts
import ".."
import "reveal.js" as Reveal

// Exclusive choice: each option carries its witness dot.
//
// Same API as SegmentedControl, which it replaces in settings.
// Switching from a solid pad to a witness dot lets long labels breathe,
// which segments truncated as soon as there were more than three options.
Flow {
    id: root

    property var options: []          // [{ label, value }]
    property var current: null
    signal picked(var value)

    Layout.fillWidth: true
    spacing: Theme.px(6)

    // Tab reaches the group; the arrows pick the option either side.
    activeFocusOnTab: true
    function stepBy(d: int): void {
        const n = root.options.length;
        if (n === 0) return;
        let i = root.options.findIndex(o => typeof o.value === "number"
            ? Math.abs((root.current ?? 0) - o.value) < 0.001 : o.value === root.current);
        i = i < 0 ? 0 : Math.max(0, Math.min(n - 1, i + d));
        root.picked(root.options[i].value);
    }
    Keys.onLeftPressed: root.stepBy(-1)
    Keys.onRightPressed: root.stepBy(1)
    onActiveFocusChanged: if (activeFocus) Reveal.into(root)
    // Under its row, in line with the row's text rather than the card edge.
    Layout.leftMargin: Theme.px(48)

    Repeater {
        model: root.options

        Rectangle {
            id: opt
            required property var modelData

            readonly property bool active:
                typeof modelData.value === "number"
                    ? Math.abs((root.current ?? 0) - modelData.value) < 0.001
                    : root.current === modelData.value

            implicitWidth: inner.implicitWidth + Theme.px(26)
            implicitHeight: Theme.px(32)
            radius: height / 2
            // The chosen one is a solid pill in the ink colour, the rest
            // outlined: the same mark the settings rail uses for a page.
            color: opt.active ? Theme.c.on
                 : (oma.containsMouse ? Theme.c.surface3 : "transparent")
            // With the keyboard on the group, the chosen one is ringed red.
            border.width: opt.active ? (root.activeFocus ? Theme.px(2) : 0) : 1
            border.color: opt.active && root.activeFocus ? Theme.c.red : Theme.c.outline

            Behavior on color { ColorAnimation { duration: Theme.fast } }

            Row {
                id: inner
                anchors.centerIn: parent
                spacing: Theme.px(7)

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.px(4)
                    height: width
                    radius: width / 2
                    color: opt.active ? Theme.c.red : Theme.c.onFaint
                    scale: opt.active ? 1.5 : 1

                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Behavior on scale {
                        NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
                    }
                }

                NText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: opt.modelData.label
                    color: opt.active ? Theme.c.surface : Theme.c.onDim
                    font.weight: opt.active ? Font.Medium : Font.Normal
                }
            }

            MouseArea {
                id: oma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(opt.modelData.value)
            }
        }
    }
}
