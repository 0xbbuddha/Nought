import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

// What is in the bar, edited in three layers:
//
//   1. The bar itself, as it will look: one row, three islands, icons
//      only, on a strip of desktop. Read-only - it is the answer.
//   2. The three zones side by side, equal widths, each titled: drag a
//      chip between them, or along its own zone to reorder. A red rule
//      shows where it will land.
//   3. Available: everything not in the bar. Drag one up into a zone, or
//      click it to drop it in the zone it usually lives in.
//
// Clicking a chip in a zone takes it out. Drag state lives here so a
// chip can travel between zones that are otherwise unrelated siblings.
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight

    readonly property real chipH: Theme.px(30)

    // ── Drag state ──────────────────────────────────────────────────────
    property string dragId: ""
    property string dragFrom: ""   // "left" / "centre" / "right" / "" (available)
    property real dragX: 0
    property real dragY: 0
    property real pressX: 0
    property real pressY: 0
    readonly property bool dragging: dragId !== ""

    function zoneItem(z: string): var {
        switch (z) {
        case "left":   return leftZone;
        case "centre": return centreZone;
        case "right":  return rightZone;
        default:       return null;
        }
    }

    function inside(item: var): bool {
        const p = item.mapFromItem(root, root.dragX, root.dragY);
        return p.x >= 0 && p.y >= 0 && p.x <= item.width && p.y <= item.height;
    }

    readonly property string hoverZone: {
        if (!root.dragging) return "";
        for (const z of ["left", "centre", "right"])
            if (root.inside(root.zoneItem(z))) return z;
        return "";
    }

    function beginDrag(id: string, from: string, x: real, y: real): void {
        root.dragId = id;
        root.dragFrom = from;
        root.dragX = root.pressX = x;
        root.dragY = root.pressY = y;
    }

    function moveDrag(x: real, y: real): void {
        root.dragX = x;
        root.dragY = y;
    }

    // Where among a zone's chips a drop lands, read off their positions
    // (zones wrap onto more than one row): row-major, left of a chip's
    // centre lands before it.
    function indexForDrop(z: string): int {
        const zone = root.zoneItem(z);
        const rep = zone?.chips ?? null;
        if (!rep) return 0;
        const p = zone.flowArea.mapFromItem(root, root.dragX, root.dragY);
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i);
            if (!it || it.itemId === root.dragId) continue;
            if (p.y >= it.y + it.height) continue;
            if (p.y < it.y) return i;
            if (p.x < it.x + it.width / 2) return i;
        }
        return rep.count;
    }

    // A press that barely moved is a click: out of the bar from a zone,
    // into its usual zone from Available. Otherwise it moves to wherever
    // it was let go, at the spot the red rule showed.
    function endDrag(): void {
        if (!root.dragging) return;
        const id = root.dragId;
        const travelled = Math.abs(root.dragX - root.pressX)
            + Math.abs(root.dragY - root.pressY);
        const target = root.hoverZone;
        if (travelled < Theme.px(6)) {
            Config.barPlace(id, root.dragFrom !== "" ? ""
                : (BarRegistry.meta(id)?.zone ?? "right"));
        } else if (target === "" && root.dragFrom !== "") {
            Config.barPlace(id, "");
        } else if (target !== "") {
            const at = root.indexForDrop(target);
            if (target !== root.dragFrom)
                Config.barPlace(id, target);   // lands at the end...
            const list = Config.barZone(target);
            const from = list.indexOf(id);
            // ...then walks back to where it was dropped. Within the same
            // zone the slot it left is gone once it is lifted out.
            const landing = (target === root.dragFrom && at > from) ? at - 1 : at;
            if (from >= 0 && landing !== from && landing < list.length)
                Config.barMove(target, from, landing - from);
        }
        root.dragId = "";
        root.dragFrom = "";
    }

    // A real-bar island: icons only, its radius scaled from the
    // configured one, the slot a drag would land in opening up.
    component MiniIsland: Rectangle {
        id: mi
        required property string zone
        readonly property var ids: Config.barZone(mi.zone)
        visible: mi.ids.length > 0
        implicitWidth: miRow.implicitWidth + Theme.px(14)
        implicitHeight: Theme.px(24)
        radius: Math.min(Config.barRadius * height / Theme.z.bar, height / 2)
        color: Theme.c.surface2
        border.width: root.hoverZone === mi.zone ? 1 : 0
        border.color: Theme.c.red
        anchors.verticalCenter: parent.verticalCenter

        Row {
            id: miRow
            anchors.centerIn: parent
            // Tight: the preview is a fraction of the screen wide, and at
            // full spacing a long right island ran over the centre one.
            spacing: Theme.px(6)
            Repeater {
                model: mi.ids
                NIcon {
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    text: BarRegistry.icon(modelData)
                    size: Theme.px(11)
                    color: root.dragId === modelData ? Theme.c.red : Theme.c.on
                }
            }
        }
    }

    // ── 2. The three zones ─────────────────────────────────────────────
    component Chip: MouseArea {
        id: chip
        required property string itemId
        required property string zone     // "" for Available
        property bool markBefore: false   // the red landing rule
        readonly property bool lifted: root.dragging && root.dragId === chip.itemId
        readonly property bool placed: chip.zone !== ""

        implicitWidth: chipRow.implicitWidth + Theme.px(22)
        implicitHeight: root.chipH
        hoverEnabled: true
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        // The page scrolls; without this a slow drag turns into a scroll.
        preventStealing: true
        opacity: chip.lifted ? 0.3 : 1
        scale: chip.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }

        onPressed: (m) => {
            const p = chip.mapToItem(root, m.x, m.y);
            root.beginDrag(chip.itemId, chip.zone, p.x, p.y);
        }
        onPositionChanged: (m) => {
            if (!chip.pressed) return;
            const p = chip.mapToItem(root, m.x, m.y);
            root.moveDrag(p.x, p.y);
        }
        onReleased: root.endDrag()

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: chip.placed
                ? (chip.containsMouse && !root.dragging ? Theme.c.surface3 : Theme.c.surface)
                : (chip.containsMouse && !root.dragging ? Theme.c.surface3 : "transparent")
            border.width: 1
            border.color: chip.containsMouse && !root.dragging
                ? (chip.placed ? Theme.c.red : Theme.c.on) : Theme.c.outline
            Behavior on color { ColorAnimation { duration: Theme.fast } }
        }

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: Theme.px(7)
            NIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: BarRegistry.icon(chip.itemId)
                size: Theme.px(13)
                color: chip.placed ? Theme.c.on : Theme.c.onDim
            }
            NText {
                anchors.verticalCenter: parent.verticalCenter
                text: BarRegistry.label(chip.itemId)
                font.pixelSize: Theme.f.small
                color: chip.placed ? Theme.c.on : Theme.c.onDim
            }
            // Hover says what a click does.
            NIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: chip.containsMouse && !root.dragging
                text: chip.placed ? "󰅖" : "󰐕"
                size: Theme.px(11)
                color: chip.placed ? Theme.c.red : Theme.c.on
            }
        }

        Rectangle {
            visible: chip.markBefore
            x: -Theme.px(5)
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.px(2)
            height: parent.height + Theme.px(4)
            radius: 1
            color: Theme.c.red
        }
    }

    component Zone: Rectangle {
        id: zoneBox
        required property string zoneName
        required property string title
        readonly property var ids: Config.barZone(zoneBox.zoneName)
        readonly property bool hot: root.hoverZone === zoneBox.zoneName
        property alias chips: rep
        property alias flowArea: flow
        // Index the drop would land on right now, -1 when not over here.
        readonly property int target: zoneBox.hot ? root.indexForDrop(zoneBox.zoneName) : -1

        Layout.fillWidth: true
        Layout.preferredWidth: 1   // three equal shares
        Layout.alignment: Qt.AlignTop
        implicitHeight: Math.max(Theme.px(132), head.height + flow.implicitHeight + Theme.px(34))
        radius: Theme.r.chip
        color: zoneBox.hot ? Theme.c.surface3 : Theme.c.surface
        border.width: zoneBox.hot ? 2 : 1
        border.color: zoneBox.hot ? Theme.c.red : Theme.c.outline
        Behavior on color { ColorAnimation { duration: Theme.fast } }

        RowLayout {
            id: head
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.px(12)
            NLabel { Layout.fillWidth: true; text: zoneBox.title.split("").join(" ") }
            NLabel { text: String(zoneBox.ids.length); color: Theme.c.red }
        }

        Flow {
            id: flow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: head.bottom
            anchors.margins: Theme.px(12)
            spacing: Theme.px(8)

            Repeater {
                id: rep
                model: zoneBox.ids
                Chip {
                    required property string modelData
                    required property int index
                    itemId: modelData
                    zone: zoneBox.zoneName
                    markBefore: zoneBox.target === index && root.dragId !== modelData
                }
            }
        }

        // Landing at the very end gets its rule after the last chip.
        Rectangle {
            readonly property var last: rep.count > 0 ? rep.itemAt(rep.count - 1) : null
            visible: zoneBox.target >= 0 && zoneBox.target === rep.count && last !== null
            x: flow.x + (last ? last.x + last.width + Theme.px(4) : 0)
            y: flow.y + (last ? last.y - Theme.px(2) : 0)
            width: Theme.px(2)
            height: root.chipH + Theme.px(4)
            radius: 1
            color: Theme.c.red
        }

        NText {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Theme.px(10)
            visible: zoneBox.ids.length === 0
            text: zoneBox.hot ? "Drop here" : "Empty"
            color: zoneBox.hot ? Theme.c.red : Theme.c.onFaint
            font.pixelSize: Theme.f.small
        }
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: Theme.px(14)

        // ── 1. The bar, as it will look ────────────────────────────────────
        Rectangle {
            id: stage
            Layout.fillWidth: true
            implicitHeight: Theme.px(64)
            radius: Theme.r.chip
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.outline
            clip: true

            DotField {
                anchors.fill: parent
                step: Theme.px(9)
                dotRadius: Theme.px(0.9)
                baseAlpha: 0.45
            }

            MiniIsland { zone: "left"; anchors.left: parent.left; anchors.leftMargin: Theme.px(14) }
            MiniIsland { zone: "centre"; anchors.horizontalCenter: parent.horizontalCenter }
            MiniIsland { zone: "right"; anchors.right: parent.right; anchors.rightMargin: Theme.px(14) }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(10)
            Zone { id: leftZone; zoneName: "left"; title: "LEFT" }
            Zone { id: centreZone; zoneName: "centre"; title: "CENTRE" }
            Zone { id: rightZone; zoneName: "right"; title: "RIGHT" }
        }

        // ── 3. Available ───────────────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.px(8)
            visible: shelf.count > 0 || root.dragging

            RowLayout {
                Layout.fillWidth: true
                NLabel { text: "A V A I L A B L E" }
                NLabel {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    color: Theme.c.onFaint
                    text: root.dragging && root.dragFrom !== "" && root.hoverZone === ""
                        ? "LET GO TO TAKE IT OUT" : "CLICK TO ADD  ·  DRAG INTO A ZONE"
                }
            }

            Flow {
                id: shelf
                Layout.fillWidth: true
                spacing: Theme.px(8)
                readonly property int count: shelfRep.count

                Repeater {
                    id: shelfRep
                    model: BarRegistry.unplaced()
                    Chip {
                        required property var modelData
                        itemId: modelData.id
                        zone: ""
                    }
                }
            }
        }

    }

    // The chip being dragged, under the pointer, above everything.
    Rectangle {
        visible: root.dragging
        z: 1000
        x: root.dragX - width / 2
        y: root.dragY - height / 2
        implicitWidth: ghostRow.implicitWidth + Theme.px(22)
        height: root.chipH
        radius: height / 2
        color: Theme.c.red
        scale: 1.06

        Row {
            id: ghostRow
            anchors.centerIn: parent
            spacing: Theme.px(7)
            NIcon { anchors.verticalCenter: parent.verticalCenter; text: BarRegistry.icon(root.dragId); size: Theme.px(13); color: Theme.c.onAccent }
            NText { anchors.verticalCenter: parent.verticalCenter; text: BarRegistry.label(root.dragId); font.pixelSize: Theme.f.small; color: Theme.c.onAccent }
        }
    }
}
