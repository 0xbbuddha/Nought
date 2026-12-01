import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."
import "../components"
import "../services"

// The dictation pill, low on the focused screen. It never takes the
// keyboard: the words are typed into whatever window had it.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    readonly property bool onFocusedMonitor:
        (Hyprland.focusedMonitor?.name ?? "") === (win.modelData?.name ?? "")
    readonly property string phase: Dictation.phase

    visible: win.phase !== "idle" && win.onFocusedMonitor
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nothing-dictation"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.px(130)
    mask: Region { item: pill }

    // Seconds spoken, while listening.
    property int seconds: 0
    Timer {
        interval: 250; repeat: true
        running: win.phase === "listening"
        onTriggered: win.seconds = Math.floor((Date.now() - Dictation.startedAt) / 1000)
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.px(70)
        width: Math.min(row.implicitWidth + Theme.px(24), win.width - Theme.px(80))
        height: Theme.px(56)
        radius: height / 2
        color: Theme.c.surface
        border.width: 1
        border.color: win.phase === "error" ? Theme.c.red : Theme.c.outline
        Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Theme.ease } }

        RowLayout {
            id: row
            anchors.left: parent.left
            anchors.leftMargin: Theme.px(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.px(14)

            // The mic: red and breathing while it listens.
            Rectangle {
                implicitWidth: Theme.px(36); implicitHeight: implicitWidth
                radius: width / 2
                color: win.phase === "listening" || win.phase === "error" ? Theme.c.red : Theme.c.surface3
                NIcon {
                    anchors.centerIn: parent
                    text: win.phase === "done" ? "󰄬" : (win.phase === "error" ? "󰍭" : "󰍬")
                    size: Theme.z.iconL
                    color: win.phase === "listening" || win.phase === "error" ? Theme.c.onAccent : Theme.c.on
                }
                SequentialAnimation on scale {
                    running: win.phase === "listening"
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.08; duration: 650; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0;  duration: 650; easing.type: Easing.InOutSine }
                }
            }

            ColumnLayout {
                spacing: Theme.px(3)
                NLabel {
                    text: {
                        switch (win.phase) {
                        case "listening": return "L I S T E N I N G   " + win.seconds + " s";
                        case "working":   return "T R A N S C R I B I N G";
                        case "done":      return Dictation.message === "" ? "T Y P E D" : "O N   T H E   C L I P B O A R D";
                        case "error":     return "N O T   T Y P E D";
                        default:          return "";
                        }
                    }
                    color: win.phase === "error" ? Theme.c.red : Theme.c.onDim
                }
                NText {
                    Layout.maximumWidth: Theme.px(420)
                    elide: Text.ElideRight
                    text: win.phase === "listening" ? "Speak, then SUPER+ALT+D again"
                        : (win.phase === "working" ? "On this machine, nothing leaves it"
                        : (Dictation.message !== "" && win.phase === "error" ? Dictation.message
                        : "“" + Dictation.lastText + "”"))
                    color: Theme.c.on
                }
            }

            // Listening: five dots in a slow wave. Working: one dot
            // travelling along them.
            Row {
                visible: win.phase === "listening" || win.phase === "working"
                spacing: Theme.px(4)
                Layout.rightMargin: Theme.px(6)
                Repeater {
                    model: 5
                    Rectangle {
                        id: d
                        required property int index
                        width: Theme.px(5); height: width; radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: win.phase === "working" && d.index === walker.at ? Theme.c.red : Theme.c.on
                        opacity: win.phase === "working" ? (d.index === walker.at ? 1 : 0.25) : 0.35 + 0.65 * d.lift
                        property real lift: 0
                        SequentialAnimation on lift {
                            running: win.phase === "listening"
                            loops: Animation.Infinite
                            PauseAnimation { duration: d.index * 110 }
                            NumberAnimation { to: 1; duration: 320; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0; duration: 320; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: (4 - d.index) * 110 }
                        }
                    }
                }
                Timer {
                    id: walker
                    property int at: 0
                    interval: 140; repeat: true
                    running: win.phase === "working"
                    onTriggered: walker.at = (walker.at + 1) % 5
                }
            }
        }
    }
}
