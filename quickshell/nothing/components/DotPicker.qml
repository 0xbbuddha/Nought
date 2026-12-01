import QtQuick
import QtQuick.Layouts
import ".."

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
            border.width: opt.active ? 0 : 1
            border.color: Theme.c.outline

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
