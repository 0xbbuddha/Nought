import QtQuick
import "../.."
import ".."
import "../../services"

// One Wi-Fi jet of the network galaxy: a beam from the core to the top or
// bottom edge, its packets as quick and as many as the throughput, with
// the rate written at the end. Its own file: as an inline component in
// NetGalaxy.qml the running shell refused it on reload ("Jet is not a
// type"), though a fresh start loaded it.
Item {
    id: jet
    required property var galaxy
    property real endY: 0
    property real rate: 0
    property bool inward: false
    property string mark: ""
    anchors.fill: parent
    visible: !jet.galaxy.bt && jet.galaxy.connected && jet.galaxy.armed

    NetBeam {
        x1: jet.galaxy.cx; y1: jet.galaxy.cy
        x2: jet.galaxy.cx; y2: jet.endY
        startInset: jet.galaxy.coreD / 2 + Theme.px(16)
        speed: 0.25 + 1.1 * jet.galaxy.level(jet.rate)
        packets: 1 + Math.round(jet.galaxy.level(jet.rate) * 4)
        inward: jet.inward
    }

    NLabel {
        x: jet.galaxy.cx + Theme.px(10)
        y: jet.endY - height / 2
        text: jet.mark + Netflow.human(jet.rate)
        color: Theme.c.onDim
    }
}
