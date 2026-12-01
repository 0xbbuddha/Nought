import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

// Part of BarPreview.qml (the bar editor); its own file because the
// running shell refuses inline components on reload.
// One chip: a bar element, in a zone or in Available. Press and drag
// to move it; a press that barely moves is a click.
MouseArea {
    id: chip
    required property var editor
    required property string itemId
    required property string zone     // "" for Available
    property bool markBefore: false   // the red landing rule
    readonly property bool lifted: editor.dragging && editor.dragId === chip.itemId
    readonly property bool placed: chip.zone !== ""

    implicitWidth: chipRow.implicitWidth + Theme.px(22)
    implicitHeight: editor.chipH
    hoverEnabled: true
    cursorShape: editor.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    // The page scrolls; without this a slow drag turns into a scroll.
    preventStealing: true
    opacity: chip.lifted ? 0.3 : 1
    scale: chip.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: Theme.fast } }
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }

    onPressed: (m) => {
        const p = chip.mapToItem(root, m.x, m.y);
        editor.beginDrag(chip.itemId, chip.zone, p.x, p.y);
    }
    onPositionChanged: (m) => {
        if (!chip.pressed) return;
        const p = chip.mapToItem(root, m.x, m.y);
        editor.moveDrag(p.x, p.y);
    }
    onReleased: editor.endDrag()

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: chip.placed
            ? (chip.containsMouse && !editor.dragging ? Theme.c.surface3 : Theme.c.surface)
            : (chip.containsMouse && !editor.dragging ? Theme.c.surface3 : "transparent")
        border.width: 1
        border.color: chip.containsMouse && !editor.dragging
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
            visible: chip.containsMouse && !editor.dragging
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
