import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "../components"
import "../services"

// Fallback pill when the Glyph Matrix is off. The pulse itself lives
// in OsdPulse so the matrix overlay can share it.
PanelWindow {
    id: win
    required property var modelData

    screen: modelData
    color: "transparent"
    visible: Config.osdEnabled && !Config.glyphEnabled && OsdPulse.shown
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nothing-osd"

    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.px(96)
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}   // purely decorative, captures nothing

    readonly property string mode: OsdPulse.mode
    readonly property real value: OsdPulse.level
    readonly property bool muted: OsdPulse.muted

    readonly property string glyph: {
        if (mode === "keyboard") return Brightness.kbdValue > 0 ? "󰌌" : "󰌐";
        if (mode === "brightness") {
            if (Brightness.extraDim) return "󰖔";
            return Brightness.value > 0.5 ? "󰃠" : "󰃞";
        }
        if (mode === "charge") return "󰂄";
        if (muted) return "󰝟";
        if (value > 0.5) return "󰕾";
        if (value > 0) return "󰖀";
        return "󰕿";
    }

    readonly property real clamped: Math.max(0, Math.min(1, win.value))
    readonly property bool dimmed: win.mode === "volume" && win.muted
    readonly property string label: {
        switch (win.mode) {
        case "keyboard":   return "KEYBOARD";
        case "brightness": return Brightness.extraDim ? "EXTRA DIM" : "BRIGHTNESS";
        case "charge":     return "CHARGING";
        default:           return win.muted ? "MUTED" : "VOLUME";
        }
    }

    NCard {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.px(16)
        radius: Theme.r.pill
        clip: true
        implicitWidth: content.implicitWidth + Theme.px(20)
        implicitHeight: Theme.px(58)

        opacity: win.visible ? 1 : 0
        y: win.visible ? 0 : Theme.px(10)
        Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutQuad } }
        Behavior on y { NumberAnimation { duration: Theme.med; easing.type: Theme.ease } }

        RowLayout {
            id: content
            anchors.centerIn: parent
            spacing: Theme.px(14)

            Rectangle {
                implicitWidth: Theme.px(40); implicitHeight: implicitWidth
                radius: width / 2
                color: win.dimmed ? Theme.c.red : Theme.c.surface3
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                NIcon {
                    anchors.centerIn: parent
                    text: win.glyph
                    size: Theme.z.iconL
                    color: win.dimmed ? Theme.c.onAccent : Theme.c.on
                }
            }

            ColumnLayout {
                spacing: Theme.px(5)

                NLabel { text: win.label.split("").join(" ") }

                // Three rows of dots lit left to right, as the Glyph
                // Matrix draws a level; the leading column in red. The
                // night-light split, when there is one, stays a gap.
                Grid {
                    id: dots
                    readonly property int cols: 26
                    readonly property int lit: Math.round(win.clamped * dots.cols)
                    readonly property int split: win.mode === "brightness" && NightLight.available
                        ? Math.round(Brightness.split * dots.cols) : -1
                    columns: dots.cols
                    rows: 3
                    flow: Grid.TopToBottom
                    columnSpacing: Theme.px(3)
                    rowSpacing: Theme.px(3)

                    Repeater {
                        model: dots.cols * 3
                        Rectangle {
                            required property int index
                            readonly property int col: Math.floor(index / 3)
                            readonly property bool on: col < dots.lit
                            width: Theme.px(4); height: width; radius: width / 2
                            color: !on ? Theme.c.onFaint
                                 : (win.dimmed ? Theme.c.onDim
                                    : (col === dots.lit - 1 ? Theme.c.red : Theme.c.on))
                            opacity: col === dots.split ? 0 : (on ? 1 : 0.45)
                            Behavior on color { ColorAnimation { duration: 90 } }
                        }
                    }
                }
            }

            DisplayText {
                Layout.preferredWidth: Theme.px(48)
                Layout.alignment: Qt.AlignVCenter
                text: Math.round(win.clamped * 100)
                size: Theme.px(24)
            }
        }
    }
}
