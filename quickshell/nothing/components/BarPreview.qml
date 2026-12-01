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

            BarMiniIsland { editor: root; zone: "left"; anchors.left: parent.left; anchors.leftMargin: Theme.px(14) }
            BarMiniIsland { editor: root; zone: "centre"; anchors.horizontalCenter: parent.horizontalCenter }
            BarMiniIsland { editor: root; zone: "right"; anchors.right: parent.right; anchors.rightMargin: Theme.px(14) }
        }

        // ── 2. The three zones (BarZone.qml, BarChip.qml) ──────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(10)
            BarZone { id: leftZone; editor: root; zoneName: "left"; title: "LEFT" }
            BarZone { id: centreZone; editor: root; zoneName: "centre"; title: "CENTRE" }
            BarZone { id: rightZone; editor: root; zoneName: "right"; title: "RIGHT" }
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
                    BarChip {
                        editor: root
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
