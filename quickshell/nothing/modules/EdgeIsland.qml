import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "../components"
import "../services"

// A small island glued to a screen edge, hidden until the pointer
// touches it - same hotzone/reveal trick as Dock.qml (a mouse area that
// slides off its own surface rather than resizing it), turned on its
// side. Left and right are two independent instances (see shell.qml):
// whichever edge the pointer reaches is the one that opens, which is
// all "right or left depending where the mouse is" needs to mean.
//
// Four quick-glance tiles, nothing new underneath: each one reads a
// service this shell already has (Weather, Notifs, Clipboard, Player).
// Clicking a tile opens a flyout with a little more of the same data,
// not a second copy of the control centre or the notification list.
PanelWindow {
    id: win
    required property var modelData
    required property string edge   // "left" | "right"

    readonly property bool leftSide: win.edge === "left"

    screen: win.modelData
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "nothing-edge-island-" + win.edge
    exclusionMode: ExclusionMode.Ignore

    // Full height, pinned to one side: anchoring both top and bottom is
    // how a layer-shell surface gets the whole screen's height here,
    // since it has no "centre vertically" anchor of its own - the
    // content below centres itself inside that instead.
    anchors {
        top: true
        bottom: true
        left: win.leftSide
        right: !win.leftSide
    }
    implicitWidth: tileW + flyoutW + Theme.px(24)

    readonly property int tileW: Theme.px(44)
    readonly property int flyoutW: Theme.px(230)

    readonly property var tiles: [
        { id: "weather",  icon: Weather.glyph, visible: Config.weatherEnabled },
        { id: "notify",   icon: Notifs.unread > 0 ? "󰂚" : "󰂛", visible: true },
        { id: "clip",     icon: "󰅌", visible: true },
        { id: "media",    icon: Player.active ? (Player.playing ? "󰏤" : "󰐊") : "󰝚", visible: true }
    ]

    property int openIndex: -1   // which tile's flyout is out, -1 none

    // ── Reveal, exactly Dock's hotzone/showDelay/hold shape ────────────
    Timer {
        id: showDelay
        interval: 180
        onTriggered: if (hotzone.containsMouse) win.armed = true
    }
    property bool armed: false
    readonly property bool hovered:
        hotzone.containsMouse || islandArea.containsMouse || flyoutArea.containsMouse
    readonly property bool revealed: win.hovered || win.armed || hold.running

    onHoveredChanged: {
        if (hotzone.containsMouse && !islandArea.containsMouse && !win.armed)
            showDelay.restart();
        if (hovered) { hold.stop(); return; }
        showDelay.stop();
        if (win.armed) hold.restart();
        win.armed = false;
    }

    Timer {
        id: hold
        interval: Config.dockHideDelay
        onTriggered: win.openIndex = -1
    }

    Region { id: hotzoneRegion; item: hotzone }
    Region { id: islandRegion; item: islandArea }
    Region { id: flyoutRegion; item: flyoutArea }

    mask: Region {
        intersection: Intersection.Combine
        regions: win.revealed
            ? (win.openIndex >= 0 ? [hotzoneRegion, islandRegion, flyoutRegion]
                                   : [hotzoneRegion, islandRegion])
            : [hotzoneRegion]
    }

    MouseArea {
        id: hotzone
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: win.leftSide ? parent.left : undefined
        anchors.right: win.leftSide ? undefined : parent.right
        width: Theme.px(2)
        height: Math.max(col.implicitHeight, Theme.px(160))
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    // ── The island itself: pushed off its own surface when hidden, the
    // same way Dock.qml's dockArea slides past parent.height instead of
    // fading in place - it is what keeps it out of the input mask too.
    MouseArea {
        id: islandArea
        anchors.verticalCenter: parent.verticalCenter
        width: win.tileW + Theme.px(12)
        height: col.implicitHeight + Theme.px(16)
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        x: {
            if (win.leftSide) return win.revealed ? 0 : -width;
            return win.revealed ? win.width - width : win.width;
        }
        Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Theme.ease } }

        NCard {
            anchors.fill: parent
            opacity: win.revealed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }

            ColumnLayout {
                id: col
                anchors.centerIn: parent
                spacing: Theme.px(8)

                Repeater {
                    model: win.tiles

                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        visible: modelData.visible
                        Layout.preferredWidth: win.tileW - Theme.px(8)
                        Layout.preferredHeight: win.tileW - Theme.px(8)
                        radius: Theme.r.chip
                        color: (win.openIndex === index || tma.containsMouse)
                            ? Theme.c.surface3 : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.fast } }

                        NIcon {
                            anchors.centerIn: parent
                            text: tile.modelData.icon
                            size: Theme.z.dockIcon
                        }

                        MouseArea {
                            id: tma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.openIndex = (win.openIndex === tile.index) ? -1 : tile.index
                        }
                    }
                }
            }
        }
    }

    // ── The flyout: a little more of the same tile's own data, next to
    // the island, toward the screen's centre - never a second control
    // centre or notification list.
    MouseArea {
        id: flyoutArea
        anchors.verticalCenter: parent.verticalCenter
        width: win.flyoutW + Theme.px(12)
        height: Math.max(flyout.implicitHeight + Theme.px(16), Theme.px(90))
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        visible: win.openIndex >= 0

        x: {
            const out = win.openIndex >= 0;
            if (win.leftSide) return out ? win.tileW + Theme.px(16) : win.tileW - width;
            return out ? win.width - win.tileW - width - Theme.px(16)
                        : win.width - win.tileW;
        }
        Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Theme.ease } }

        NCard {
            id: flyout
            anchors.left: win.leftSide ? parent.left : undefined
            anchors.right: win.leftSide ? undefined : parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: win.flyoutW
            implicitHeight: body.implicitHeight + Theme.px(24)
            opacity: win.openIndex >= 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }

            readonly property var id: win.openIndex >= 0 ? win.tiles[win.openIndex].id : ""
            readonly property var lastNotif: Notifs.history[0] ?? null

            ColumnLayout {
                id: body
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.px(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(8)

                // ── Weather ─────────────────────────────────────────
                ColumnLayout {
                    visible: flyout.id === "weather"
                    spacing: Theme.px(2)
                    NText { text: Weather.city; font.pixelSize: Theme.f.body; elide: Text.ElideRight; Layout.fillWidth: true }
                    NText { text: Weather.temp + "° - " + Weather.desc; color: Theme.c.onDim; font.pixelSize: Theme.f.tiny }
                    NText { text: "H " + Weather.hi + "° L " + Weather.lo + "°"; color: Theme.c.onDim; font.pixelSize: Theme.f.tiny }
                }

                // ── Notifications ───────────────────────────────────
                ColumnLayout {
                    visible: flyout.id === "notify"
                    spacing: Theme.px(6)
                    NText {
                        text: flyout.lastNotif ? flyout.lastNotif.app : "No notifications"
                        font.pixelSize: Theme.f.body
                    }
                    NText {
                        visible: flyout.lastNotif !== null
                        text: flyout.lastNotif?.summary ?? ""
                        color: Theme.c.onDim
                        font.pixelSize: Theme.f.tiny
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    NPillButton {
                        text: "Open"
                        onActivated: { win.openIndex = -1; GlobalState.notifCenterOpen = true; }
                    }
                }

                // ── Clipboard ────────────────────────────────────────
                ColumnLayout {
                    visible: flyout.id === "clip"
                    spacing: Theme.px(4)
                    Repeater {
                        model: Clipboard.items.slice(0, 3)
                        NText {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.isImage ? "Image" : modelData.preview
                            elide: Text.ElideRight
                            font.pixelSize: Theme.f.tiny
                        }
                    }
                    NText {
                        visible: Clipboard.items.length === 0
                        text: "Clipboard is empty"
                        color: Theme.c.onDim
                        font.pixelSize: Theme.f.tiny
                    }
                    NPillButton {
                        text: "Open"
                        onActivated: { win.openIndex = -1; GlobalState.launchWith(";"); }
                    }
                }

                // ── Media ────────────────────────────────────────────
                ColumnLayout {
                    visible: flyout.id === "media"
                    spacing: Theme.px(4)
                    NText {
                        text: Player.active ? Player.cleanTitle : "Nothing is playing"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        font.pixelSize: Theme.f.body
                    }
                    NText {
                        visible: Player.active
                        text: Player.subtitle
                        color: Theme.c.onDim
                        font.pixelSize: Theme.f.tiny
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        visible: Player.active
                        spacing: Theme.px(10)
                        NPillButton { text: "󰒮"; onActivated: Player.previous() }
                        NPillButton { text: Player.playing ? "󰏤" : "󰐊"; onActivated: Player.playPause() }
                        NPillButton { text: "󰒭"; onActivated: Player.next() }
                    }
                }
            }
        }
    }
}
