import QtQuick
import ".."
import "../services"
import "glyph/draw.js" as Draw

// HH:MM drawn the way the Glyph Matrix draws it: the same 5x7 digits
// (glyph/draw.js), every dot of the grid present, the lit ones in ink and
// the rest a ghost, so it reads as a display rather than as type. The
// colon is the one accent, and it ticks with the seconds.
Row {
    id: root

    property string text: "00:00"
    property real dot: Theme.px(14)
    property real gap: Theme.px(5)
    property bool tick: true
    // 0..1: how much of each digit is printed, top to bottom (DotMatrix).
    property real reveal: 1

    spacing: root.dot + root.gap

    Repeater {
        model: root.text.split("")

        Item {
            id: cell
            required property string modelData
            readonly property bool colon: cell.modelData === ":"
            implicitWidth: cell.colon ? root.dot : digit.implicitWidth
            implicitHeight: 7 * root.dot + 6 * root.gap

            DotMatrix {
                id: digit
                visible: !cell.colon
                pattern: Draw.BIG[cell.modelData] ?? Draw.BIG[" "]
                dot: root.dot
                gap: root.gap
                reveal: root.reveal
                offColor: Theme.c.onFaint
                offOpacity: 0.35
            }

            // Two dots at rows 2 and 4, as the 5x7 face places them.
            Repeater {
                model: cell.colon ? [2, 4] : []
                Rectangle {
                    required property int modelData
                    y: modelData * (root.dot + root.gap)
                    width: root.dot
                    height: width
                    radius: width / 2
                    color: Theme.c.red
                    opacity: (root.tick && Time.now.getSeconds() % 2 === 1 ? 0.25 : 1)
                             * Math.max(0, root.reveal * 2 - 1)
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                }
            }
        }
    }
}
