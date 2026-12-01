import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import ".."
import "../components"
import "../services"

// The edge rail, after serpantinum's floating quick actions, in Nothing's
// terms. Left and right are two instances (see shell.qml).
//
//   1. Rest the pointer on the edge: a thin handle peeks out where you are.
//   2. Touch the handle: a rail of tabs slides out, glued to the edge, its
//      corners curving into the screen edge rather than stepping off it.
//   3. Click a tab: the rail grows into a panel with that module. Click the
//      lit tab again to fold it back; scroll on the rail to change tab.
//   4. Leave it and it goes home, unless pinned (the dot at the top).
//
// One Shape draws rail and panel together, so growing is a single surface
// stretching rather than a second card appearing next to the first.
// Every module reads a service the shell already has.
PanelWindow {
    id: win
    required property var modelData
    required property string edge   // "left" | "right"

    readonly property bool leftSide: win.edge === "left"

    screen: win.modelData
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "nothing-edge-island-" + win.edge
    // The keyboard only for the notes, and only once clicked into.
    WlrLayershell.keyboardFocus: win.open && win.expanded && win.modules[win.current].id === "notes"
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: win.leftSide; right: !win.leftSide }
    implicitWidth: win.railW + win.panelW + win.fillet + Theme.px(8)

    // ── Geometry ──────────────────────────────────────────────────────
    readonly property int railW: Theme.px(52)
    readonly property int panelW: Theme.px(320)
    readonly property int fillet: Theme.px(22)      // concave, into the edge
    readonly property int corner: Theme.px(22)      // convex, the inner side
    readonly property int tabS: Theme.px(38)
    readonly property int tabGap: Theme.px(4)
    readonly property int railPad: Theme.px(10)
    readonly property int pinS: Theme.px(26)
    readonly property int topGuard: Theme.z.barWin + Theme.px(8)

    readonly property var modules: [
        { id: "media",   icon: Player.active ? (Player.playing ? "󰏤" : "󰐊") : "󰝚", title: "NOW PLAYING" },
        { id: "weather", icon: Weather.glyph, title: "WEATHER" },
        { id: "notify",  icon: Notifs.unread > 0 ? "󰂚" : "󰂜", title: "NOTIFICATIONS" },
        { id: "clip",    icon: "󰅌", title: "CLIPBOARD" },
        { id: "notes",   icon: "󰠮", title: "NOTES" },
        { id: "system",  icon: "󰍛", title: "SYSTEM" }
    ]
    readonly property int railH: win.railPad * 2 + win.pinS + Theme.px(14)
        + win.modules.length * win.tabS + (win.modules.length - 1) * win.tabGap

    // ── State ─────────────────────────────────────────────────────────
    property bool peek: false
    property bool open: false
    property bool expanded: false
    property bool pinned: false
    property int current: 0
    property real peekY: win.height / 2
    property real anchorY: win.height / 2
    property bool tracking: false   // anchorY animates only while out
    // Typing in the notes holds the rail out even if the pointer wanders.
    property bool typing: false

    readonly property bool inside: hotzone.containsMouse || handleMa.containsMouse
                                   || hover.hovered

    function openAt(y: real): void {
        win.tracking = false;
        win.anchorY = y;
        win.tracking = true;
        win.open = true;
        win.peek = false;
    }
    function close(): void {
        win.open = false;
        win.expanded = false;
        win.peek = false;
    }
    function pick(i: int): void {
        if (i === win.current && win.expanded) { win.expanded = false; return; }
        win.current = i;
        win.expanded = true;
        if (win.modules[i].id === "notify") Notifs.markAllSeen();
    }

    // Edge → handle after a beat, so sweeping past the edge does nothing.
    Timer {
        id: peekDelay
        interval: 220
        onTriggered: if (hotzone.containsMouse && !win.open) win.peek = true
    }
    Timer {
        id: handleDelay
        interval: 110
        onTriggered: if (handleMa.containsMouse) win.openAt(win.peekY)
    }
    Timer {
        id: leave
        interval: win.expanded ? 1100 : 550
        onTriggered: if (!win.inside && !win.pinned && !win.typing) win.close()
    }
    onInsideChanged: {
        if (win.inside) { leave.stop(); return; }
        if (win.open && !win.pinned) leave.restart();
        else if (win.peek) peekHide.restart();
    }
    Timer {
        id: peekHide
        interval: 300
        onTriggered: if (!win.inside) win.peek = false
    }

    // ── Motion ────────────────────────────────────────────────────────
    property real showP: win.open ? 1 : 0
    Behavior on showP { NumberAnimation { duration: 380; easing.type: Easing.OutQuart } }
    property real expandP: win.expanded ? 1 : 0
    Behavior on expandP { NumberAnimation { duration: 420; easing.type: Easing.OutQuart } }

    readonly property real moduleH: Math.max(win.railH,
        (mod.item?.implicitHeight ?? 0) + Theme.px(64))
    property real panelH: win.moduleH
    Behavior on panelH { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }

    readonly property real cardW: win.railW + win.panelW * win.expandP
    readonly property real cardH: win.railH + (win.panelH - win.railH) * win.expandP
    property real cardY: {
        const lo = win.topGuard + win.fillet;
        const hi = win.height - win.fillet - Theme.px(8) - win.cardH;
        return Math.max(lo, Math.min(hi, win.anchorY - win.railH / 2));
    }
    Behavior on cardY {
        enabled: win.tracking
        NumberAnimation { duration: 400; easing.type: Easing.OutExpo }
    }

    // ── Input mask ────────────────────────────────────────────────────
    Region { id: hotRegion; item: hotzone }
    Region { id: handleRegion; item: handle }
    Region { id: slideRegion; item: slider }
    mask: Region {
        regions: win.showP > 0.01 ? [hotRegion, slideRegion]
               : (win.peek ? [hotRegion, handleRegion] : [hotRegion])
    }

    // ── The edge ──────────────────────────────────────────────────────
    MouseArea {
        id: hotzone
        x: win.leftSide ? 0 : win.width - width
        y: win.topGuard
        width: Theme.px(3)
        height: win.height - win.topGuard
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onContainsMouseChanged: if (containsMouse && !win.open) peekDelay.restart()
        onPositionChanged: (m) => { if (!win.open) win.peekY = m.y + y; }
    }

    // ── The handle ────────────────────────────────────────────────────
    Rectangle {
        id: handle
        readonly property bool hot: handleMa.containsMouse
        width: hot ? Theme.px(9) : Theme.px(5)
        height: Theme.px(84)
        radius: width / 2
        x: win.leftSide ? Theme.px(4) : win.width - width - Theme.px(4)
        y: Math.max(win.topGuard, Math.min(win.height - height - Theme.px(8),
                                           win.peekY - height / 2))
        color: hot ? Theme.c.red : Theme.c.onDim
        border.width: 1
        border.color: Theme.c.surface
        opacity: win.peek && !win.open ? 1 : 0
        scale: win.peek && !win.open ? 1 : 0.5
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        Behavior on width { NumberAnimation { duration: Theme.fast } }
        Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutExpo } }
        Behavior on color { ColorAnimation { duration: Theme.fast } }

        MouseArea {
            id: handleMa
            anchors.fill: parent
            anchors.margins: -Theme.px(12)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: if (containsMouse) handleDelay.restart()
            onClicked: { win.openAt(win.peekY); win.pick(win.current); }
        }
    }

    // ── Rail + panel ──────────────────────────────────────────────────
    Item {
        id: slider
        readonly property real slide: (1 - win.showP) * (win.cardW + win.fillet + Theme.px(8))
        width: win.cardW + win.fillet
        height: win.cardH + win.fillet * 2
        y: win.cardY - win.fillet
        x: win.leftSide ? -slide : win.width - width + slide
        visible: win.showP > 0.01

        // Distance from the screen edge → local x, for either side.
        function ex(d: real, w: real): real {
            return win.leftSide ? d : slider.width - d - w;
        }

        HoverHandler { id: hover }

        WheelHandler {
            onWheel: (e) => {
                const n = win.modules.length;
                const step = e.angleDelta.y < 0 ? 1 : -1;
                win.current = (win.current + step + n) % n;
                if (win.modules[win.current].id === "notify") Notifs.markAllSeen();
            }
        }

        Shape {
            id: surface
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { xScale: win.leftSide ? 1 : -1; origin.x: surface.width / 2 }

            readonly property real w: win.cardW
            readonly property real h: win.cardH
            readonly property real f: win.fillet
            readonly property real r: Math.min(win.corner, h / 2, w / 2)

            ShapePath {
                fillColor: Theme.c.surface
                strokeColor: Theme.c.outline
                strokeWidth: 1
                startX: 0; startY: 0
                PathArc { x: surface.f; y: surface.f; radiusX: surface.f; radiusY: surface.f
                          direction: PathArc.Counterclockwise }
                PathLine { x: surface.w - surface.r; y: surface.f }
                PathArc { x: surface.w; y: surface.f + surface.r
                          radiusX: surface.r; radiusY: surface.r }
                PathLine { x: surface.w; y: surface.f + surface.h - surface.r }
                PathArc { x: surface.w - surface.r; y: surface.f + surface.h
                          radiusX: surface.r; radiusY: surface.r }
                PathLine { x: surface.f; y: surface.f + surface.h }
                PathArc { x: 0; y: surface.h + surface.f * 2; radiusX: surface.f; radiusY: surface.f
                          direction: PathArc.Counterclockwise }
                // Back up past the edge, so the outline never draws along it.
                PathLine { x: -2; y: surface.h + surface.f * 2 }
                PathLine { x: -2; y: 0 }
                PathLine { x: 0; y: 0 }
            }
        }

        // The house texture, faint, inside the card only.
        DotField {
            x: slider.ex(0, win.cardW)
            y: win.fillet
            width: win.cardW
            height: win.cardH
            opacity: 0.18
            step: Theme.px(16)
        }

        // ── Rail ─────────────────────────────────────────────────────
        Item {
            id: rail
            x: slider.ex(0, win.railW)
            y: win.fillet
            width: win.railW
            height: win.railH

            // Pin: a ring, filled red while pinned.
            Rectangle {
                id: pin
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.railPad
                width: win.pinS
                height: width
                radius: width / 2
                color: pinMa.containsMouse ? Theme.c.surface3 : "transparent"
                border.width: 1
                border.color: win.pinned ? Theme.c.red : Theme.c.outline
                Rectangle {
                    anchors.centerIn: parent
                    width: win.pinned ? Theme.px(8) : Theme.px(4)
                    height: width
                    radius: width / 2
                    color: win.pinned ? Theme.c.red : Theme.c.onDim
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                }
                MouseArea {
                    id: pinMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        win.pinned = !win.pinned;
                        if (!win.pinned && !win.inside) leave.restart();
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: pin.y + pin.height + Theme.px(6)
                width: Theme.px(16)
                height: 1
                color: Theme.c.outline
            }

            readonly property real tabsY: pin.y + pin.height + Theme.px(14)
            function tabY(i: int): real { return rail.tabsY + i * (win.tabS + win.tabGap); }

            // The lit pill travels like a worm: the leading end moves
            // first, the trailing end catches up.
            property int prev: win.current
            property bool down: true
            Connections {
                target: win
                function onCurrentChanged(): void {
                    rail.down = win.current > rail.prev;
                    rail.prev = win.current;
                }
            }
            property real hiTop: rail.tabY(win.current)
            property real hiBot: rail.tabY(win.current) + win.tabS
            Behavior on hiTop { NumberAnimation { duration: rail.down ? 360 : 200; easing.type: Easing.OutExpo } }
            Behavior on hiBot { NumberAnimation { duration: rail.down ? 200 : 360; easing.type: Easing.OutExpo } }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: rail.hiTop
                width: win.tabS
                height: rail.hiBot - rail.hiTop
                radius: width / 2
                color: win.expanded ? Theme.c.red : Theme.c.surface3
                Behavior on color { ColorAnimation { duration: Theme.med } }
            }

            Repeater {
                model: win.modules
                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool lit: win.current === tab.index
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: rail.tabY(tab.index)
                    width: win.tabS
                    height: win.tabS
                    scale: tma.pressed ? 0.92 : (tma.containsMouse ? 1.08 : 1)
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

                    NIcon {
                        anchors.centerIn: parent
                        text: tab.modelData.icon
                        size: Theme.px(17)
                        color: tab.lit && win.expanded ? Theme.c.onAccent
                             : (tab.lit || tma.containsMouse ? Theme.c.on : Theme.c.onDim)
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                    }

                    // Unread count, as one red dot.
                    Rectangle {
                        visible: tab.modelData.id === "notify" && Notifs.unread > 0
                        x: parent.width - width - Theme.px(6)
                        y: Theme.px(6)
                        width: Theme.px(6)
                        height: width
                        radius: width / 2
                        color: tab.lit && win.expanded ? Theme.c.onAccent : Theme.c.red
                    }

                    MouseArea {
                        id: tma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.pick(tab.index)
                    }
                }
            }
        }

        // ── Panel ────────────────────────────────────────────────────
        // Clipped to the part of the card that exists so far, the content
        // laid out at full width inside and pinned to the rail's side, so
        // it is uncovered by the growing surface rather than squeezed.
        Item {
            id: panel
            readonly property real cw: win.panelW - Theme.px(20)
            x: slider.ex(win.railW + Theme.px(4), width)
            y: win.fillet + Theme.px(18)
            width: Math.max(0, Math.min(cw, win.cardW - win.railW - Theme.px(16)))
            height: win.cardH - Theme.px(36)
            clip: true
            opacity: Math.max(0, win.expandP * 1.6 - 0.6)
            visible: win.expandP > 0.01

            Item {
                x: win.leftSide ? 0 : panel.width - width
                width: panel.cw
                height: panel.height

                NLabel {
                    id: title
                    text: win.modules[win.current].title.split("").join(" ")
                    color: Theme.c.onDim
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: title.verticalCenter
                    width: Theme.px(5); height: width; radius: width / 2
                    color: Theme.c.red
                }

                Loader {
                    id: mod
                    // Only while the panel is out: the media module keeps
                    // Cava reading the mixer for as long as it exists.
                    active: win.expandP > 0.01
                    anchors.top: title.bottom
                    anchors.topMargin: Theme.px(12)
                    width: parent.width
                    sourceComponent: {
                        switch (win.modules[win.current].id) {
                        case "media":   return cMedia;
                        case "weather": return cWeather;
                        case "notify":  return cNotify;
                        case "clip":    return cClip;
                        case "notes":   return cNotes;
                        default:        return cSystem;
                        }
                    }
                }
            }
        }
    }

    // ── Modules ───────────────────────────────────────────────────────
    // Now playing: the cover blurred into the whole module behind, the
    // cover itself, the track, the controls, and the music itself as
    // columns of dots (Cava), lit while this tab is on screen.
    Component {
        id: cMedia
        Item {
            id: media
            implicitHeight: Theme.px(236)

            Component.onCompleted: Cava.addListener()
            Component.onDestruction: Cava.removeListener()

            readonly property bool hasArt: Player.artUrl !== ""

            // ── Backdrop ─────────────────────────────────────────
            Image {
                id: backdrop
                anchors.fill: parent
                source: Player.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
                sourceSize: Qt.size(128, 128)
            }
            Rectangle {
                id: backMask
                anchors.fill: parent
                radius: Theme.r.chip
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: backdrop
                visible: media.hasArt && backdrop.status === Image.Ready
                blurEnabled: true
                blur: 1
                blurMax: 48
                saturation: -0.15
                maskEnabled: true
                maskSource: backMask
                opacity: 0.45
            }
            // Keeps the type readable whatever the cover is.
            Rectangle {
                anchors.fill: parent
                radius: Theme.r.chip
                color: Theme.c.surface
                opacity: media.hasArt ? 0.45 : 0
                border.width: 1
                border.color: Theme.c.outline
            }

            // ── Cover, track, controls ───────────────────────────
            Row {
                id: head
                x: Theme.px(12)
                y: Theme.px(12)
                width: parent.width - Theme.px(24)
                spacing: Theme.px(12)

                Item {
                    id: cover
                    width: Theme.px(76)
                    height: width
                    Image {
                        id: art
                        anchors.fill: parent
                        source: Player.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: false
                        layer.enabled: true
                    }
                    Rectangle {
                        id: artMask
                        anchors.fill: parent
                        radius: Theme.r.tiny
                        visible: false
                        layer.enabled: true
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: art
                        maskEnabled: true
                        maskSource: artMask
                        visible: art.status === Image.Ready
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.r.tiny
                        visible: art.status !== Image.Ready
                        color: Theme.c.surface2
                        border.width: 1
                        border.color: Theme.c.outline
                        NIcon { anchors.centerIn: parent; text: "󰝚"; size: Theme.px(26); color: Theme.c.onFaint }
                    }
                }

                Column {
                    width: head.width - cover.width - head.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(3)
                    NText {
                        width: parent.width
                        text: Player.active ? Player.cleanTitle : "Nothing is playing"
                        font.pixelSize: Theme.f.big
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        color: Player.active ? Theme.c.on : Theme.c.onDim
                    }
                    NText {
                        width: parent.width
                        visible: Player.active
                        text: Player.subtitle
                        color: Theme.c.onDim
                        font.pixelSize: Theme.f.small
                        elide: Text.ElideRight
                    }
                    Row {
                        visible: Player.active
                        topPadding: Theme.px(6)
                        spacing: Theme.px(8)
                        CircleButton { icon: "󰒮"; size: Theme.px(30); enabled: Player.canPrev; opacity: enabled ? 1 : 0.35; onActivated: Player.previous() }
                        Rectangle {
                            width: Theme.px(36); height: width; radius: width / 2
                            color: Theme.c.red
                            NIcon {
                                anchors.centerIn: parent
                                text: Player.playing ? "󰏤" : "󰐊"
                                size: Theme.px(16)
                                color: Theme.c.onAccent
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Player.playPause()
                            }
                        }
                        CircleButton { icon: "󰒭"; size: Theme.px(30); enabled: Player.canNext; opacity: enabled ? 1 : 0.35; onActivated: Player.next() }
                    }
                }
            }

            // ── The music, in dots ───────────────────────────────
            // One column per Cava bar, lit from the bottom, the top dot
            // of a lit column in red. Unlit dots stay as a ghost grid.
            Canvas {
                id: viz
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Theme.px(12)
                height: Theme.px(108)
                readonly property int rows: 9
                property color ink: Theme.c.on
                property color ghost: Theme.c.onFaint
                property color accent: Theme.c.red

                Connections {
                    target: Cava
                    function onValuesChanged(): void { viz.requestPaint(); }
                }
                onWidthChanged: requestPaint()
                onInkChanged: requestPaint()

                onPaint: {
                    const g = getContext("2d");
                    g.reset();
                    const n = Cava.bars;
                    const vals = Cava.values ?? [];
                    const cw = width / n, rh = height / viz.rows;
                    const r = Math.max(1.2, Math.min(cw, rh) * 0.26);
                    for (let i = 0; i < n; i++) {
                        const v = (Cava.available && Player.playing) ? (vals[i] ?? 0) : 0;
                        const lit = Math.round(Math.min(1, v) * viz.rows);
                        for (let k = 0; k < viz.rows; k++) {
                            const on = k < lit;
                            g.globalAlpha = on ? 1 : 0.45;
                            g.fillStyle = !on ? viz.ghost : (k === lit - 1 ? viz.accent : viz.ink);
                            g.beginPath();
                            g.arc(i * cw + cw / 2, height - (k * rh + rh / 2), r, 0, Math.PI * 2);
                            g.fill();
                        }
                    }
                }
            }
        }
    }

    Component {
        id: cWeather
        ColumnLayout {
            spacing: Theme.px(4)
            NText {
                visible: !Weather.ready
                text: Config.weatherEnabled ? "Fetching the sky…" : "Weather is off in Settings"
                color: Theme.c.onDim
            }
            RowLayout {
                visible: Weather.ready
                spacing: Theme.px(14)
                DisplayText { text: Weather.temp + "°"; size: Theme.px(56) }
                ColumnLayout {
                    spacing: Theme.px(4)
                    // Nothing's own dot icon, as on the weather widgets.
                    DotGlyph {
                        kind: Weather.dotKind
                        Layout.preferredWidth: Theme.px(44)
                        Layout.preferredHeight: Theme.px(44)
                    }
                    NText { text: Weather.desc; color: Theme.c.onDim; font.pixelSize: Theme.f.small }
                }
            }
            NLabel {
                visible: Weather.ready
                Layout.topMargin: Theme.px(6)
                text: Weather.city + "   ·   H " + Weather.hi + "°   L " + Weather.lo + "°"
            }
        }
    }

    Component {
        id: cNotify
        ColumnLayout {
            spacing: Theme.px(6)
            NText {
                visible: Notifs.history.length === 0
                text: "All quiet."
                color: Theme.c.onDim
            }
            Repeater {
                model: Notifs.history.slice(0, 4)
                Rectangle {
                    id: n
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: nCol.implicitHeight + Theme.px(16)
                    radius: Theme.r.tiny
                    color: nMa.containsMouse ? Theme.c.surface3 : Theme.c.surface2
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    ColumnLayout {
                        id: nCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Theme.px(10)
                        spacing: Theme.px(2)
                        RowLayout {
                            Layout.fillWidth: true
                            NLabel { Layout.fillWidth: true; text: n.modelData.appName || "app"; elide: Text.ElideRight }
                            NLabel { text: Notifs.relative(n.modelData.time); color: Theme.c.onFaint }
                        }
                        NText {
                            Layout.fillWidth: true
                            text: n.modelData.summary
                            elide: Text.ElideRight
                            font.pixelSize: Theme.f.small
                        }
                    }
                    MouseArea {
                        id: nMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Notifs.activate(n.modelData); win.close(); }
                    }
                }
            }
            RowLayout {
                Layout.topMargin: Theme.px(4)
                spacing: Theme.px(8)
                NPillButton {
                    text: "Open all"
                    onActivated: { win.close(); GlobalState.notifCenterOpen = true; }
                }
                NPillButton {
                    visible: Notifs.history.length > 0
                    text: "Clear"
                    danger: true
                    onActivated: Notifs.clearHistory()
                }
            }
        }
    }

    Component {
        id: cClip
        ColumnLayout {
            spacing: Theme.px(4)
            NText {
                visible: Clipboard.items.length === 0
                text: Clipboard.available ? "Nothing copied yet." : "cliphist is not installed"
                color: Theme.c.onDim
            }
            Repeater {
                model: Clipboard.items.slice(0, 6)
                Rectangle {
                    id: c
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: Theme.px(30)
                    radius: Theme.r.tiny
                    color: cMa.containsMouse ? Theme.c.surface3 : Theme.c.surface2
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.px(10)
                        anchors.rightMargin: Theme.px(10)
                        spacing: Theme.px(8)
                        NLabel { text: String(c.index + 1); color: Theme.c.red }
                        NText {
                            Layout.fillWidth: true
                            text: c.modelData.isImage ? "Image" : c.modelData.preview
                            color: c.modelData.isImage ? Theme.c.onDim : Theme.c.on
                            elide: Text.ElideRight
                            font.pixelSize: Theme.f.small
                        }
                        NIcon { visible: cMa.containsMouse; text: "󰆏"; size: Theme.z.icon; color: Theme.c.onDim }
                    }
                    MouseArea {
                        id: cMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Clipboard.copy(c.modelData.id, c.modelData.preview)
                    }
                }
            }
            NPillButton {
                Layout.topMargin: Theme.px(4)
                text: "Open history"
                onActivated: { win.close(); GlobalState.launchWith(";"); }
            }
        }
    }

    // A scratchpad on dot-grid paper, saved as you type (Config.quickNotes).
    Component {
        id: cNotes
        ColumnLayout {
            spacing: Theme.px(8)

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.px(230)
                radius: Theme.r.tiny
                color: Theme.c.surface2
                border.width: 1
                border.color: note.activeFocus ? Theme.c.red : Theme.c.outline
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                clip: true

                // Nothing's notebook: dots on the line pitch.
                DotField {
                    anchors.fill: parent
                    step: note.lineH
                    opacity: 0.5
                }

                Flickable {
                    id: flick
                    anchors.fill: parent
                    anchors.margins: Theme.px(12)
                    contentWidth: width
                    contentHeight: note.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    TextEdit {
                        id: note
                        readonly property real lineH: Math.max(Theme.px(16), fontMetrics.height)
                        width: flick.width
                        text: Config.quickNotes
                        color: Theme.c.on
                        font.family: Theme.f.sans
                        font.pixelSize: Theme.f.body
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        selectionColor: Theme.c.red
                        selectedTextColor: Theme.c.onAccent
                        onTextChanged: save.restart()
                        onActiveFocusChanged: win.typing = activeFocus
                        Component.onDestruction: win.typing = false
                        onCursorRectangleChanged: {
                            const r = cursorRectangle;
                            if (r.y < flick.contentY) flick.contentY = r.y;
                            else if (r.y + r.height > flick.contentY + flick.height)
                                flick.contentY = r.y + r.height - flick.height;
                        }
                        Keys.onEscapePressed: note.focus = false
                        FontMetrics { id: fontMetrics; font: note.font }
                    }

                    NText {
                        visible: note.text === "" && !note.activeFocus
                        text: "Jot something down…"
                        color: Theme.c.onFaint
                    }
                }

                Timer {
                    id: save
                    interval: 450
                    onTriggered: {
                        if (Config.quickNotes === note.text) return;
                        Config.quickNotes = note.text;
                        Config.save();
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.px(8)
                NLabel {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: kept.running ? "IN ESSENTIAL SPACE"
                        : (save.running ? "SAVING" : (note.text.length + " CHARS · SAVED"))
                    color: (kept.running || save.running) ? Theme.c.red : Theme.c.onFaint
                }
                NPillButton {
                    visible: note.text !== ""
                    text: "Copy"
                    onActivated: Clipboard.setText(note.text)
                }
                // Into Essential Space as a note (SUPER+A finds it): the
                // selection if there is one, the whole page otherwise.
                // Straight to the store rather than addNote, which would
                // take a note starting with "=" for a sum to work out.
                NPillButton {
                    visible: note.text.trim() !== ""
                    text: "Keep"
                    onActivated: {
                        const t = (note.selectedText !== "" ? note.selectedText : note.text).trim();
                        if (t === "") return;
                        Essentials.run(["add", "note"], t);
                        kept.restart();
                    }
                    Timer { id: kept; interval: 2500 }
                }
                // Two clicks: setting the text drops the undo history, so a
                // stray click must not be able to wipe the page.
                NPillButton {
                    id: clear
                    property bool sure: false
                    visible: note.text !== ""
                    text: clear.sure ? "Sure?" : "Clear"
                    danger: true
                    onActivated: {
                        if (!clear.sure) { clear.sure = true; disarm.restart(); return; }
                        clear.sure = false;
                        note.text = "";
                        save.restart();
                    }
                    Timer { id: disarm; interval: 3000; onTriggered: clear.sure = false }
                }
            }
        }
    }

    Component {
        id: cSystem
        ColumnLayout {
            spacing: Theme.px(10)
            Repeater {
                model: [
                    { label: "CPU", value: Sys.cpu, extra: Sys.cpuTemp > 0 ? Sys.cpuTemp + "°" : "" },
                    { label: "RAM", value: Sys.ram, extra: "" },
                    { label: "GPU", value: Sys.gpu, extra: Sys.gpuTemp > 0 ? Sys.gpuTemp + "°" : "", hide: !Sys.gpuSeen }
                ]
                ColumnLayout {
                    id: s
                    required property var modelData
                    visible: !s.modelData.hide
                    Layout.fillWidth: true
                    spacing: Theme.px(5)
                    RowLayout {
                        Layout.fillWidth: true
                        NLabel { Layout.fillWidth: true; text: s.modelData.label }
                        NLabel { text: s.modelData.extra; color: Theme.c.onFaint }
                        NText {
                            text: Math.round(s.modelData.value * 100) + "%"
                            font.family: Theme.f.mono
                            font.pixelSize: Theme.f.small
                            color: s.modelData.value > 0.85 ? Theme.c.red : Theme.c.on
                        }
                    }
                    DotBar {
                        Layout.fillWidth: true
                        implicitHeight: Theme.z.dot
                        count: 28
                        value: s.modelData.value
                        onColor: s.modelData.value > 0.85 ? Theme.c.red : Theme.c.on
                    }
                }
            }
            NLabel {
                Layout.topMargin: Theme.px(2)
                text: "UP " + Sys.prettyUptime()
                color: Theme.c.onFaint
            }
        }
    }
}
