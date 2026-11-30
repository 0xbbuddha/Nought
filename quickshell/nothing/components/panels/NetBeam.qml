import QtQuick
import "../.."

// One energy beam of the network galaxy: a dotted track from (x1, y1) to
// (x2, y2) with red packets running along it, Nothing's take on
// serpantinum's lightning. Dots, not a shader: the track is the same dot
// language as the orbits, and the packets are the one accent in motion.
//
// `speed` is in track lengths per second; `packets` how many are on the
// track at once (up to five); `inward` runs them from (x2, y2) to (x1, y1).
// `startInset` and `endInset` keep the beam off the core and the body.
Item {
    id: root

    property real x1: 0
    property real y1: 0
    property real x2: 0
    property real y2: 0
    property real startInset: 0
    property real endInset: 0
    property real speed: 0.45
    property int packets: 2
    property bool inward: false
    property color ink: Theme.c.red

    readonly property real len: Math.hypot(root.x2 - root.x1, root.y2 - root.y1)
    readonly property real run: Math.max(0, root.len - root.startInset - root.endInset)

    x: root.x1
    y: root.y1
    width: root.len
    height: 1
    transformOrigin: Item.TopLeft
    rotation: Math.atan2(root.y2 - root.y1, root.x2 - root.x1) * 180 / Math.PI

    property real phase: 0
    FrameAnimation {
        running: root.visible && root.run > 0
        onTriggered: root.phase = (root.phase + frameTime * root.speed) % 1
    }

    // The track.
    Repeater {
        model: 18
        Rectangle {
            required property int index
            readonly property real t: (index + 0.5) / 18
            width: Theme.px(2)
            height: width
            radius: width / 2
            x: root.startInset + t * root.run - width / 2
            y: -height / 2
            color: Theme.c.onFaint
            // Fades out toward both ends so the beam grows from the core.
            opacity: 0.25 + 0.6 * Math.sin(t * Math.PI)
        }
    }

    // The packets, brightest mid-run.
    Repeater {
        model: 5
        Rectangle {
            id: packet
            required property int index
            readonly property real t: {
                const p = (root.phase + packet.index / Math.max(1, root.packets)) % 1;
                return root.inward ? 1 - p : p;
            }
            visible: packet.index < root.packets
            width: Theme.px(4)
            height: width
            radius: width / 2
            x: root.startInset + packet.t * root.run - width / 2
            y: -height / 2
            color: root.ink
            opacity: Math.sin(packet.t * Math.PI)
        }
    }
}
