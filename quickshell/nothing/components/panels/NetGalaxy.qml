import QtQuick
import QtQuick.Shapes
import Quickshell.Bluetooth
import "../.."
import ".."
import "../../services"

// Wi-Fi or Bluetooth as a small galaxy, after serpantinum's network
// popup, redrawn in Nothing's terms: a core in the middle, what the radio
// can reach on three dotted orbits around it, one red accent.
//
// Distance from the core means something here, which it did not in the
// original: the strongest networks (or, for Bluetooth, what is connected
// and paired) take the inner orbit. Orbits turn at Kepler-ish speeds,
// inner faster, and stop dead while the pointer is on any body so nothing
// slides out from under a click. Bodies at the bottom of an orbit are
// "in front": a touch larger and brighter, drawn over the ones behind.
//
// The core says the state: OFF (click to power on), scanning (ripples),
// connected (red, hold to disconnect), or, for a network that wants a
// password, it opens into the field itself.
Item {
    id: root

    property string kind: "wifi"
    property bool active: false

    readonly property bool bt: root.kind === "bt"
    readonly property bool powered: root.bt ? Net.btPowered : Net.wifiEnabled

    implicitHeight: Math.round(width * 0.8)

    readonly property real cx: width / 2
    readonly property real cy: height / 2

    // ── Geometry ──────────────────────────────────────────────────────
    readonly property real pillH: Theme.px(26)
    readonly property real pillW: Theme.px(104)
    readonly property real coreD: Math.max(Theme.px(76), Math.min(Theme.px(104),
                                           Math.min(width, height) * 0.26))
    readonly property real outerRx: width / 2 - root.pillW / 2 - Theme.px(8)
    readonly property real outerRy: height / 2 - root.pillH / 2 - Theme.px(10)
    // With two stars in the middle the orbits stand a little further out.
    readonly property var ringFactor: root.multi ? [0.76, 0.88, 1.0] : [0.6, 0.8, 1.0]
    readonly property var ringCap:    [3, 5, 7]
    readonly property var ringStart:  [0, 3, 8]
    readonly property var ringSpeed:  [1.0, 0.68, 0.46]

    function ringOf(rank: int): int { return rank < 3 ? 0 : (rank < 8 ? 1 : 2); }
    function countIn(ring: int): int {
        return Math.max(1, Math.min(root.ringCap[ring], root.bodies.length - root.ringStart[ring]));
    }

    // ── What orbits ───────────────────────────────────────────────────
    function keyOf(b: var): string { return root.bt ? String(b.address) : String(b.name); }

    readonly property var bodies: {
        if (!root.powered)
            return [];
        // Connected devices are the core (one) or the stars (several),
        // never satellites as well. Strangers wait for a name.
        if (root.bt)
            return Net.btNamed.filter(d => !d.connected).slice(0, 15);
        // Strength in quarters, then the name: ranked by raw percent, two
        // networks a point apart traded orbits on every scan.
        return Net.networks.filter(n => !n.connected).sort((a, b) => {
            // signalStrength is 0..1.
            const qa = Math.floor((a.signalStrength ?? 0) * 4);
            const qb = Math.floor((b.signalStrength ?? 0) * 4);
            return qa !== qb ? qb - qa : String(a.name).localeCompare(String(b.name));
        }).slice(0, 15);
    }

    // A ListModel kept in step by key rather than the array itself: a
    // Repeater on an array rebuilds every delegate on every scan, which
    // replayed the entrance each few seconds.
    property var lookup: ({})
    property string hoverKey: ""

    // Dragging a body onto the core joins it, the same as a click, for
    // when the orbit is crowded. dragPos is in this item's coordinates.
    property string dragKey: ""
    property point dragPos: Qt.point(0, 0)
    readonly property var dragBody: root.dragKey !== "" ? (root.lookup[root.dragKey] ?? null) : null
    readonly property bool dragOnCore: {
        if (root.dragKey === "")
            return false;
        const p = root.dragPos;
        if (!root.multi)
            return Math.hypot(p.x - root.cx, p.y - root.cy) < root.coreD / 2 + Theme.px(14);
        // Anywhere in the middle the stars turn in counts.
        return Math.hypot(p.x - root.cx, p.y - root.cy) < root.coreD * 0.5 + root.starD / 2 + Theme.px(10);
    }

    // Leave a body where it was let go: it stays there, out of orbit,
    // until double-clicked.
    function pinAt(key: string, x: real, y: real): void {
        const pins = Object.assign({}, Config.galaxyPins ?? {});
        pins[key] = [Math.max(0.06, Math.min(0.94, x / root.width)),
                     Math.max(0.06, Math.min(0.94, y / root.height))];
        Config.galaxyPins = pins;
        Config.save();
    }
    function unpin(key: string): void {
        const pins = Object.assign({}, Config.galaxyPins ?? {});
        if (!(key in pins)) return;
        delete pins[key];
        Config.galaxyPins = pins;
        Config.save();
    }

    function join(b: var): void {
        if (!b) return;
        if (root.bt) Net.btConnect(b);
        else Net.connectWifi(b);
    }

    // Battery as five dots, as Nothing draws it: 0..1 in, lit count out.
    function battDots(v: real): int { return Math.max(1, Math.ceil(Math.min(1, v) * 5)); }
    ListModel { id: orbit }

    function sync(): void {
        if (root.hoverKey !== "")
            return;   // frozen under the pointer, caught up on leave
        const list = root.bodies;
        const keys = list.map(b => root.keyOf(b));
        const map = {};
        list.forEach((b, i) => map[keys[i]] = b);
        root.lookup = map;
        for (let i = orbit.count - 1; i >= 0; i--)
            if (keys.indexOf(orbit.get(i).key) < 0)
                orbit.remove(i);
        keys.forEach((k, i) => {
            let at = -1;
            for (let j = 0; j < orbit.count; j++)
                if (orbit.get(j).key === k) { at = j; break; }
            if (at < 0)
                orbit.append({ key: k, rank: i });
            else if (orbit.get(at).rank !== i)
                orbit.setProperty(at, "rank", i);
        });
    }
    onBodiesChanged: Qt.callLater(root.sync)
    onHoverKeyChanged: if (root.hoverKey === "") Qt.callLater(root.sync)
    Component.onCompleted: root.sync()

    // ── Connected ─────────────────────────────────────────────────────
    readonly property var linked: root.bt ? Net.btConnected
                                          : (Net.activeWifi ? [Net.activeWifi] : [])
    readonly property bool connected: root.linked.length > 0

    // Two or more Bluetooth devices connected: each is a star of its own,
    // turning slowly around the middle, instead of one core reading
    // "2 devices".
    readonly property bool multi: root.bt && root.linked.length >= 2
    readonly property real starD: Math.max(Theme.px(54), root.coreD * 0.66)
    function starAt(i: int, n: int): point {
        // Taller than wide: room for a name between two stars stacked,
        // and side by side they stay clear of the inner orbit's pills.
        const a = i / n * Math.PI * 2 + root.spin * 0.8 - Math.PI / 2;
        return Qt.point(root.cx + Math.cos(a) * root.coreD * 0.5,
                        root.cy + Math.sin(a) * root.starD * 0.95);
    }
    readonly property bool asking: !root.bt && Net.wifiAsk !== ""
    readonly property var askNet: root.asking
        ? (Net.networks.find(n => n.name === Net.wifiAsk) ?? null) : null

    function disconnectAll(): void {
        for (const d of root.linked.slice()) {
            if (root.bt) Net.btConnect(d);
            else Net.connectWifi(d);
        }
    }

    // ── One clock for the whole system ────────────────────────────────
    property real spin: 0
    NumberAnimation on spin {
        from: 0; to: Math.PI * 2
        duration: 150000
        loops: Animation.Infinite
        running: root.visible && root.active
        paused: running && (root.hoverKey !== "" || root.dragKey !== "")
    }

    // Replays the fly-out each time the panel is opened or powered on.
    readonly property bool armed: root.active && root.powered && root.visible
    signal launch()
    onArmedChanged: {
        if (root.armed) {
            root.launch();
            Qt.callLater(() => root.forceActiveFocus());
        } else {
            root.pick = -1;
            root.hoverKey = "";
        }
    }

    // ── Keyboard ──────────────────────────────────────────────────────
    // Arrows walk the bodies, strongest first; the one picked is shown
    // as if pointed at (and the orbits hold still). Enter or Space joins
    // it, Delete forgets it, Esc lets go of the pick, then closes.
    property int pick: -1
    function walk(step: int): void {
        const n = root.bodies.length;
        if (n === 0) return;
        root.pick = root.pick < 0 ? (step > 0 ? 0 : n - 1) : (root.pick + step + n) % n;
        root.hoverKey = root.keyOf(root.bodies[root.pick]);
    }
    Keys.onPressed: (e) => {
        if (root.asking)
            return;           // the password field has the keys
        const b = root.pick >= 0 ? root.bodies[root.pick] : null;
        switch (e.key) {
        case Qt.Key_Right: case Qt.Key_Down: case Qt.Key_Tab:
            root.walk(1); break;
        case Qt.Key_Left: case Qt.Key_Up: case Qt.Key_Backtab:
            root.walk(-1); break;
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space:
            if (b) root.join(b);
            else if (!root.powered) { if (root.bt) Net.toggleBt(); else Net.toggleWifi(); }
            break;
        case Qt.Key_Delete:
            if (b && root.bt && (b.paired || b.trusted)) b.forget();
            else if (b && !root.bt && b.known) Net.forgetNetwork(b);
            break;
        case Qt.Key_Escape:
            if (root.pick >= 0) { root.pick = -1; root.hoverKey = ""; }
            else { GlobalState.netPanel = ""; GlobalState.controlCenterOpen = false; }
            break;
        default:
            return;
        }
        e.accepted = true;
    }

    // ── Stars ─────────────────────────────────────────────────────────
    // Fixed from the index, not Math.random(), so the sky stays put.
    Repeater {
        model: 30
        Rectangle {
            id: star
            required property int index
            readonly property real seed: ((star.index * 37 + 11) % 97) / 97
            x: seed * root.width
            y: (((star.index * 53 + 29) % 97) / 97) * root.height
            width: Theme.px(1 + (star.index % 3 === 0 ? 1 : 0))
            height: width
            radius: width / 2
            color: Theme.c.onDim
            opacity: 0.1
            SequentialAnimation on opacity {
                running: root.armed
                loops: Animation.Infinite
                NumberAnimation { to: 0.06; duration: 1100 + star.seed * 1700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.5;  duration: 1100 + star.seed * 1700; easing.type: Easing.InOutSine }
            }
        }
    }

    // ── Orbits, dotted ────────────────────────────────────────────────
    Canvas {
        id: rings
        anchors.fill: parent
        opacity: root.powered ? 1 : 0.35
        Behavior on opacity { NumberAnimation { duration: Theme.med } }
        property color ink: Theme.c.onFaint
        onInkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.fillStyle = rings.ink;
            const r = Theme.px(1);
            for (let i = 0; i < 3; i++) {
                const rx = root.outerRx * root.ringFactor[i];
                const ry = root.outerRy * root.ringFactor[i];
                const n = Math.round(48 + i * 18);
                for (let k = 0; k < n; k++) {
                    const a = k / n * Math.PI * 2;
                    g.beginPath();
                    g.arc(root.cx + Math.cos(a) * rx, root.cy + Math.sin(a) * ry, r, 0, Math.PI * 2);
                    g.fill();
                }
            }
        }
    }

    // ── Energy beams ──────────────────────────────────────────────────
    // Under the bodies, over the orbits. Wi-Fi: two jets through the core,
    // what goes out running up and what comes in running down, quicker and
    // denser with the real throughput (Netflow). Bluetooth: one beam from
    // the core to each connected device, filled in by the bodies below.
    function level(bps: real): real { return Math.min(1, Math.log10(1 + bps) / 7); }

    Item {
        id: beamLayer
        anchors.fill: parent
        z: 0.5
        opacity: root.asking ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.med } }

        // Two fixed instances rather than a Repeater over the rates: a
        // model rebuilt on every Netflow tick would reset the packets.
        NetJet { galaxy: root; endY: Theme.px(14); rate: Netflow.tx; mark: "↑ " }
        NetJet { galaxy: root; endY: root.height - Theme.px(14); rate: Netflow.rx; inward: true; mark: "↓ " }

        // Several stars: a beam from each to the next, the pair (or ring)
        // they make read as one system.
        Repeater {
            model: root.multi ? (root.linked.length === 2 ? 1 : root.linked.length) : 0
            NetBeam {
                required property int index
                readonly property point a: root.starAt(index, root.linked.length)
                readonly property point b: root.starAt((index + 1) % root.linked.length, root.linked.length)
                x1: a.x; y1: a.y; x2: b.x; y2: b.y
                startInset: root.starD / 2 + Theme.px(4)
                endInset: root.starD / 2 + Theme.px(4)
                speed: 0.35
                packets: 2
            }
        }
    }

    // A single red comet on the middle orbit: the one accent in motion.
    Rectangle {
        readonly property real a: -root.spin * 2.4
        visible: root.powered
        width: Theme.px(5)
        height: width
        radius: width / 2
        color: Theme.c.red
        x: root.cx + Math.cos(a) * root.outerRx * root.ringFactor[1] - width / 2
        y: root.cy + Math.sin(a) * root.outerRy * root.ringFactor[1] - height / 2
        z: (Math.sin(a) + 1) / 2
    }

    // ── Bodies ────────────────────────────────────────────────────────
    Repeater {
        model: orbit

        delegate: Rectangle {
            id: node
            required property string key
            required property int rank

            readonly property var body: root.lookup[node.key] ?? null
            readonly property int ring: root.ringOf(node.rank)
            readonly property int slot: node.rank - root.ringStart[node.ring]
            readonly property bool hovered: root.hoverKey === node.key
            readonly property bool linked: node.body?.connected ?? false
            readonly property bool known: root.bt ? (node.body?.paired ?? false)
                                                  : (node.body?.known ?? false)
            readonly property bool busy: root.bt
                ? (node.body?.pairing
                   || node.body?.state === BluetoothDeviceState.Connecting
                   || node.body?.state === BluetoothDeviceState.Disconnecting) ?? false
                : (Net.pendingNet !== null && Net.pendingNet === node.body)

            // Placement, all animated so a re-rank glides instead of jumps.
            property real baseAngle: node.slot / root.countIn(node.ring) * Math.PI * 2
                                     + node.ring * 0.55
            Behavior on baseAngle { NumberAnimation { duration: 900; easing.type: Easing.OutExpo } }
            property real factor: root.ringFactor[node.ring]
            Behavior on factor { NumberAnimation { duration: 900; easing.type: Easing.OutExpo } }
            property real reach: 0

            readonly property real angle: node.baseAngle + root.spin * root.ringSpeed[node.ring]
            readonly property var pin: (Config.galaxyPins ?? {})[node.key] ?? null
            readonly property bool held: root.dragKey === node.key
            // Pinned or in hand: in front, full size, out of the orbit.
            readonly property real depth: (node.pin || node.held) ? 1 : (Math.sin(node.angle) + 1) / 2

            function go(): void {
                fly.stop();
                node.reach = 0;
                fly.start();
            }
            SequentialAnimation {
                id: fly
                PauseAnimation { duration: 60 + node.rank * 35 }
                NumberAnimation { target: node; property: "reach"; to: 1; duration: 700; easing.type: Easing.OutBack }
            }
            Component.onCompleted: if (root.armed) node.go()

            Connections {
                target: root
                function onLaunch(): void { node.go(); }
            }

            // Pinned or in hand, kept inside the map whatever its width.
            function inside(v: real, size: real, span: real): real {
                return Math.max(0, Math.min(span - size, v - size / 2));
            }
            x: node.held ? node.inside(root.dragPos.x, width, root.width)
             : node.pin ? node.inside(node.pin[0] * root.width, width, root.width)
             : root.cx + Math.cos(node.angle) * root.outerRx * node.factor * node.reach - width / 2
            y: node.held ? node.inside(root.dragPos.y, height, root.height)
             : node.pin ? node.inside(node.pin[1] * root.height, height, root.height)
             : root.cy + Math.sin(node.angle) * root.outerRy * node.factor * node.reach - height / 2
            z: node.held ? 40 : (node.hovered ? 10 : 1 + node.depth)
            scale: (0.84 + 0.16 * node.depth) * (node.hovered ? 1.1 : 1)
            opacity: Math.min(1, node.reach * 1.4) * (node.hovered ? 1 : 0.5 + 0.5 * node.depth)
                     * node.pulse
            Behavior on scale { NumberAnimation { duration: Theme.fast } }

            readonly property bool offersUnpin: node.pin !== null && node.hovered && !node.held
            height: root.pillH
            width: Math.min(node.hovered ? Theme.px(220) : root.pillW,
                            row.implicitWidth + Theme.px(20))
                   + (node.offersUnpin ? Theme.px(22) : 0)
            Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Theme.ease } }
            radius: height / 2
            clip: true
            color: node.linked ? Theme.c.red : (node.hovered ? Theme.c.surface3 : Theme.c.surface2)
            border.width: 1
            border.color: node.linked ? Theme.c.red : (node.hovered ? Theme.c.red : Theme.c.outline)
            Behavior on color { ColorAnimation { duration: Theme.fast } }

            // Breathes mid-handshake. Its own property, multiplied in, so
            // stopping it cannot break the opacity binding above.
            property real pulse: 1
            SequentialAnimation on pulse {
                running: node.busy
                loops: Animation.Infinite
                NumberAnimation { to: 0.3; duration: 520 }
                NumberAnimation { to: 1; duration: 520 }
                onStopped: node.pulse = 1
            }

            Row {
                id: row
                anchors.verticalCenter: parent.verticalCenter
                x: Theme.px(10)
                spacing: Theme.px(6)

                NIcon {
                    id: nodeIcon
                    anchors.verticalCenter: parent.verticalCenter
                    size: Theme.z.icon
                    color: node.linked ? Theme.c.onAccent
                         : (node.known ? Theme.c.red : Theme.c.onDim)
                    text: {
                        if (root.bt)
                            return Net.btGlyph(node.body);
                        const s = (node.body?.signalStrength ?? 0) * 100;
                        return s >= 75 ? "󰤨" : s >= 50 ? "󰤥" : s >= 25 ? "󰤢" : "󰤟";
                    }
                }

                NText {
                    anchors.verticalCenter: parent.verticalCenter
                    // From the pill's cap, never from its live width: that
                    // width is itself measured from this text.
                    width: Math.min(implicitWidth,
                        (node.hovered ? Theme.px(220) : root.pillW) - Theme.px(26) - nodeIcon.width
                        - (batt.visible ? batt.width + row.spacing : 0))
                    elide: Text.ElideRight
                    font.pixelSize: Theme.f.small
                    color: node.linked ? Theme.c.onAccent : Theme.c.on
                    text: {
                        const b = node.body;
                        if (!b) return "";
                        const name = root.bt ? (b.name || b.address) : b.name;
                        if (!node.hovered) return name;
                        const tail = root.bt ? Net.btStatus(b)
                                             : Math.round((b.signalStrength ?? 0) * 100) + "%";
                        return tail ? name + "  ·  " + tail : name;
                    }
                }

                // The device's own battery, when BlueZ knows it.
                Row {
                    id: batt
                    readonly property real level: node.body?.battery ?? 0
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.bt && (node.body?.batteryAvailable ?? false)
                    spacing: Theme.px(2)
                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            readonly property bool lit: index < root.battDots(batt.level)
                            width: Theme.px(3); height: width; radius: width / 2
                            color: !lit ? (node.linked ? Qt.rgba(1, 1, 1, 0.35) : Theme.c.onFaint)
                                 : (batt.level < 0.2 ? (node.linked ? Theme.c.onAccent : Theme.c.red)
                                    : (node.linked ? Theme.c.onAccent : Theme.c.on))
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: root.dragKey === node.key ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point from: Qt.point(0, 0)
                property bool dragged: false
                onContainsMouseChanged: {
                    if (containsMouse) { root.pick = -1; root.hoverKey = node.key; }
                    else if (root.hoverKey === node.key && !pressed && root.pick < 0) root.hoverKey = "";
                }
                onPressed: (m) => { from = Qt.point(m.x, m.y); dragged = false; }
                onPositionChanged: (m) => {
                    if (!pressed || !(pressedButtons & Qt.LeftButton)) return;
                    if (!dragged && Math.hypot(m.x - from.x, m.y - from.y) < Theme.px(8)) return;
                    dragged = true;
                    root.dragKey = node.key;
                    root.dragPos = mapToItem(root, m.x, m.y);
                }
                onReleased: {
                    if (root.dragKey === node.key) {
                        if (root.dragOnCore && !node.linked) {
                            root.unpin(node.key);
                            root.join(node.body);
                        } else {
                            root.pinAt(node.key, root.dragPos.x, root.dragPos.y);
                        }
                        root.dragKey = "";
                    }
                    if (!containsMouse && root.hoverKey === node.key) root.hoverKey = "";
                }
                onClicked: (e) => {
                    const b = node.body;
                    if (!b || dragged) return;
                    if (e.button === Qt.RightButton) {
                        // Forget: the saved network, or the pairing.
                        if (root.bt && (b.paired || b.trusted)) b.forget();
                        else if (!root.bt && b.known) Net.forgetNetwork(b);
                        return;
                    }
                    root.join(b);
                }
            }

            // Pinned: back into orbit, from a small mark on its right.
            NIcon {
                id: unpinMark
                visible: node.offersUnpin
                anchors.right: parent.right
                anchors.rightMargin: Theme.px(9)
                anchors.verticalCenter: parent.verticalCenter
                text: "󰑓"
                size: Theme.z.icon
                color: unpinMa.containsMouse ? Theme.c.red : Theme.c.onDim
            }
            MouseArea {
                id: unpinMa
                anchors.fill: unpinMark
                anchors.margins: -Theme.px(5)
                visible: node.offersUnpin
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.unpin(node.key)
            }
        }
    }

    // ── The core ──────────────────────────────────────────────────────
    // Ripples while looking, a slow halo once connected.
    Repeater {
        model: 3
        Rectangle {
            id: ripple
            required property int index
            anchors.centerIn: core
            width: root.coreD
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Theme.c.red
            opacity: 0
            visible: root.armed && !root.connected && !root.asking
            SequentialAnimation {
                running: ripple.visible
                loops: Animation.Infinite
                PauseAnimation { duration: ripple.index * 800 }
                ParallelAnimation {
                    NumberAnimation { target: ripple; property: "scale"; from: 1; to: 2.6; duration: 2400; easing.type: Easing.OutSine }
                    NumberAnimation { target: ripple; property: "opacity"; from: 0.7; to: 0; duration: 2400; easing.type: Easing.OutSine }
                }
                PauseAnimation { duration: (2 - ripple.index) * 800 }
            }
        }
    }

    Rectangle {
        anchors.centerIn: core
        width: root.coreD + Theme.px(26)
        height: width
        radius: width / 2
        color: Theme.c.red
        opacity: root.connected && !root.asking && !root.multi ? 0.14 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.med } }
        SequentialAnimation on scale {
            running: root.connected && root.armed
            loops: Animation.Infinite
            NumberAnimation { to: 1.12; duration: 2000; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0;  duration: 2000; easing.type: Easing.InOutSine }
        }
    }

    // Hold-to-disconnect, drawn as an arc closing around the core.
    property real hold: 0
    NumberAnimation {
        id: holdIn
        target: root; property: "hold"; to: 1
        duration: 900; easing.type: Easing.InSine
        onFinished: if (root.hold >= 1) { root.disconnectAll(); holdOut.start(); }
    }
    NumberAnimation {
        id: holdOut
        target: root; property: "hold"; to: 0
        duration: 300; easing.type: Easing.OutQuad
    }

    Shape {
        anchors.centerIn: core
        width: root.coreD + Theme.px(14)
        height: width
        visible: root.hold > 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.c.red
            strokeWidth: Theme.px(2)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: (root.coreD + Theme.px(14)) / 2
                centerY: centerX
                radiusX: centerX - Theme.px(2)
                radiusY: radiusX
                startAngle: -90
                sweepAngle: 360 * root.hold
            }
        }
    }

    Rectangle {
        id: core
        visible: !root.multi
        anchors.centerIn: parent
        z: 20
        width: root.asking ? Math.min(root.width - Theme.px(40), Theme.px(250)) : root.coreD
        height: root.asking ? Theme.px(96) : root.coreD
        radius: root.asking ? Theme.r.card : width / 2
        Behavior on width  { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
        Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
        Behavior on radius { NumberAnimation { duration: 420; easing.type: Theme.ease } }

        color: root.connected && !root.asking ? Theme.c.red : Theme.c.surface2
        border.width: 1
        border.color: root.dragOnCore ? Theme.c.red
                    : root.connected && !root.asking ? Theme.c.red
                    : (coreMa.containsMouse ? Theme.c.on : Theme.c.outline)
        Behavior on color { ColorAnimation { duration: Theme.med } }
        scale: root.dragOnCore ? 1.1 : (coreMa.pressed && !root.connected ? 0.95 : 1)
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack } }

        // Idle / off / connected face.
        Column {
            anchors.centerIn: parent
            spacing: Theme.px(3)
            visible: !root.asking
            width: parent.width - Theme.px(14)

            NIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                size: Theme.px(22)
                color: root.connected ? Theme.c.onAccent
                     : (root.powered ? Theme.c.on : Theme.c.onDim)
                text: {
                    if (!root.powered) return "󰐥";
                    if (root.connected && root.bt && root.linked.length === 1)
                        return Net.btGlyph(root.linked[0]);
                    return root.bt ? (root.connected ? "󰂱" : "󰂯") : Net.glyph;
                }
                id: coreIcon
                SequentialAnimation on opacity {
                    running: root.armed && !root.connected
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.4; duration: 1000; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1;   duration: 1000; easing.type: Easing.InOutSine }
                    onStopped: coreIcon.opacity = 1
                }
            }

            NText {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, parent.width)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                visible: root.connected
                font.pixelSize: Theme.f.small
                font.weight: Font.Medium
                color: Theme.c.onAccent
                text: root.linked.length > 1 ? root.linked.length + " devices"
                    : (root.linked[0]?.name ?? "")
            }

            NLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.connected ? Theme.c.onAccent : Theme.c.onDim
                opacity: root.connected ? 0.8 : 1
                text: {
                    if (!root.powered) return "OFF";
                    if (coreMa.containsMouse && root.connected) return "HOLD";
                    if (root.dragKey !== "") return root.dragOnCore ? "DROP" : "DRAG HERE";
                    if (root.connected && root.bt && root.linked.length === 1
                            && (root.linked[0].batteryAvailable ?? false))
                        return Math.round(root.linked[0].battery * 100) + "%";
                    if (root.connected) return root.bt ? "LINKED"
                        : Math.round(Net.strength * 100) + "%";
                    if (root.bt && Net.btWorking) return "PAIRING";
                    return root.bodies.length > 0 ? root.bodies.length + " FOUND" : "LOOKING";
                }
            }
        }

        MouseArea {
            id: coreMa
            anchors.fill: parent
            visible: !root.asking
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: if (root.connected) { holdOut.stop(); holdIn.start(); }
            onReleased: if (holdIn.running) { holdIn.stop(); holdOut.start(); }
            onClicked: {
                if (!root.powered) {
                    if (root.bt) Net.toggleBt(); else Net.toggleWifi();
                } else if (!root.connected && root.bt && !Net.btScanning) {
                    Net.scanBt(true);
                }
            }
        }

        // The password, asked for by the core itself.
        Column {
            anchors.centerIn: parent
            width: parent.width - Theme.px(28)
            spacing: Theme.px(8)
            visible: root.asking
            opacity: root.asking ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.med } }

            NLabel {
                width: parent.width
                elide: Text.ElideRight
                text: "PASSWORD FOR " + Net.wifiAsk
            }

            Row {
                width: parent.width
                spacing: Theme.px(6)

                NField {
                    id: psk
                    width: parent.width - Theme.px(28)
                    implicitHeight: Theme.px(30)
                    secret: true
                    placeholder: "Password"
                    onSubmitted: (v) => {
                        const n = root.askNet;
                        psk.clear();
                        Net.connectWifiPsk(n, v);
                    }
                    onEscaped: { psk.clear(); Net.cancelWifiAsk(); }
                    onVisibleChanged: if (visible) takeFocus()
                }

                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "󰅖"
                    size: Theme.px(22)
                    onActivated: { psk.clear(); Net.cancelWifiAsk(); }
                }
            }
        }
    }

    // ── The stars: one per connected device, when there are several ───
    // Each turns slowly around the middle, carries its device's glyph and
    // battery, and lets go of it when held, like the single core does.
    Repeater {
        model: root.multi ? root.linked : []

        Item {
            id: star
            required property var modelData
            required property int index
            readonly property point at: root.starAt(star.index, root.linked.length)
            readonly property bool hasBatt: star.modelData?.batteryAvailable ?? false
            readonly property real level: star.modelData?.battery ?? 0
            z: 20
            width: root.starD
            height: width
            x: star.at.x - width / 2
            y: star.at.y - height / 2

            property real hold: 0
            NumberAnimation {
                id: starIn
                target: star; property: "hold"; to: 1
                duration: 900; easing.type: Easing.InSine
                onFinished: if (star.hold >= 1) { Net.btConnect(star.modelData); starOut.start(); }
            }
            NumberAnimation { id: starOut; target: star; property: "hold"; to: 0; duration: 300 }

            // A slow halo, as the single core has.
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + Theme.px(16)
                height: width
                radius: width / 2
                color: Theme.c.red
                opacity: root.dragOnCore ? 0.3 : 0.14
            }

            Shape {
                anchors.centerIn: parent
                width: parent.width + Theme.px(12)
                height: width
                visible: star.hold > 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.c.red
                    strokeWidth: Theme.px(2)
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: (root.starD + Theme.px(12)) / 2
                        centerY: centerX
                        radiusX: centerX - Theme.px(2)
                        radiusY: radiusX
                        startAngle: -90
                        sweepAngle: 360 * star.hold
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.c.red
                scale: starMa.pressed ? 0.95 : (starMa.containsMouse ? 1.05 : 1)
                Behavior on scale { NumberAnimation { duration: Theme.fast } }

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.px(4)
                    NIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Net.btGlyph(star.modelData)
                        size: Theme.px(18)
                        color: Theme.c.onAccent
                    }
                    // Its battery as five dots, when BlueZ knows it.
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: star.hasBatt
                        spacing: Theme.px(2)
                        Repeater {
                            model: 5
                            Rectangle {
                                required property int index
                                width: Theme.px(3); height: width; radius: width / 2
                                color: index < root.battDots(star.level) ? Theme.c.onAccent
                                                                          : Qt.rgba(1, 1, 1, 0.3)
                            }
                        }
                    }
                }
            }

            // Its name under it; "hold" while the pointer is on it.
            NLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: Theme.px(6)
                width: Math.min(implicitWidth, Theme.px(110))
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: starMa.containsMouse ? "HOLD TO DROP"
                    : String(star.modelData?.name || star.modelData?.address || "")
                color: starMa.containsMouse ? Theme.c.red : Theme.c.on
            }

            MouseArea {
                id: starMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: { starOut.stop(); starIn.start(); }
                onReleased: if (starIn.running) { starIn.stop(); starOut.start(); }
            }
        }
    }
}
