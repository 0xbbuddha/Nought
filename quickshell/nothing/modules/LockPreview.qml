import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."
import "../components"

// The lock screen without the lock: the same LockFace, inert, on an
// overlay over the focused screen. For choosing widgets and a background
// without locking yourself out to look. Esc or a click closes it.
PanelWindow {
    id: win
    required property var modelData

    screen: win.modelData
    readonly property bool onFocusedMonitor:
        (Hyprland.focusedMonitor?.name ?? "") === (win.modelData?.name ?? "")

    visible: GlobalState.lockPreview && win.onFocusedMonitor
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nothing-lock-preview"
    WlrLayershell.keyboardFocus: win.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // Built on open, so the widgets light up in turn as on a real lock.
    Loader {
        anchors.fill: parent
        active: win.visible
        sourceComponent: LockFace {
            screen: win.modelData
            preview: true
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: GlobalState.lockPreview = false
    }

    Item {
        anchors.fill: parent
        focus: win.visible
        Keys.onEscapePressed: GlobalState.lockPreview = false
    }

    // Says it is a preview, so nobody types a password into it.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.px(22)
        width: badge.implicitWidth + Theme.px(28)
        height: Theme.px(30)
        radius: height / 2
        color: Theme.c.surface2
        border.width: 1
        border.color: Theme.c.red

        Row {
            id: badge
            anchors.centerIn: parent
            spacing: Theme.px(8)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(6); height: width; radius: width / 2
                color: Theme.c.red
            }
            NLabel {
                anchors.verticalCenter: parent.verticalCenter
                text: "PREVIEW  ·  ESC OR CLICK TO CLOSE"
                color: Theme.c.on
            }
        }
    }
}
