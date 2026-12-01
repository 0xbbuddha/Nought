import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."
import "../components"
import "../services"

// Session menu. Explicit confirmation: nothing destructive on a single click.
PanelWindow {
    id: win
    required property var modelData

    screen: modelData

    // Shown only on the focused monitor.
    readonly property bool onFocusedMonitor:
        (Hyprland.focusedMonitor?.name ?? "") === (win.modelData?.name ?? "")
    color: "transparent"
    visible: GlobalState.sessionOpen && onFocusedMonitor
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nothing-session"
    WlrLayershell.keyboardFocus: win.visible
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore

    property int armed: -1     // index waiting for confirmation
    // True once an armed action may actually fire. The lock screen's
    // pending action arrives here already armed, with no click of its
    // own in this menu yet - without this gap a reflexive click the
    // instant the menu appears (aimed at dismissing it, not confirming
    // anything) would fire a destructive action on what is, in this
    // window's own lifecycle, a single click.
    property bool armReady: true

    function armPending(): void {
        const i = win.actions.findIndex(a => a.id === Lock.pendingAction);
        if (i >= 0) {
            win.armed = i;
            win.armReady = false;
            armGrace.restart();
        }
    }

    Timer { id: armGrace; interval: 400; onTriggered: win.armReady = true }

    onVisibleChanged: {
        win.pick = -1;
        win.shown = false;
        if (visible) {
            Qt.callLater(() => win.shown = true);
            win.armPending();
        } else {
            win.armed = -1;
            win.armReady = true;
            Lock.pendingAction = "";
        }
    }

    Component.onCompleted: if (visible) win.armPending()

    readonly property var actions: [
        { icon: "󰌾", label: "Lock",      run: () => Power.lock(),     confirm: false },
        { icon: "󰤄", label: "Sleep",     run: () => Power.suspend(),  confirm: false },
        { icon: "󰗽", label: "Log out",   run: () => Power.logout(),   confirm: true, id: "logout" },
        { icon: "󰜉", label: "Restart",   run: () => Power.reboot(),   confirm: true, id: "reboot" },
        { icon: "󰐥", label: "Shut down", run: () => Power.poweroff(), confirm: true, id: "poweroff" }
    ]

    function trigger(i: int): void {
        const a = win.actions[i];
        if (a.confirm && (win.armed !== i || !win.armReady)) { win.armed = i; return; }
        GlobalState.sessionOpen = false;
        a.run();
    }

    // An armed action waits three seconds for its second press, then
    // stands down: the ring of dots around it is that wait running out.
    property real armLeft: 0
    onArmedChanged: {
        disarm.stop();
        if (win.armed >= 0) { win.armLeft = 1; disarm.start(); }
    }
    NumberAnimation {
        id: disarm
        target: win; property: "armLeft"
        from: 1; to: 0; duration: 3000
        onFinished: win.armed = -1
    }

    // The keyboard's pick: arrows move it, Enter presses it.
    property int pick: -1
    property bool shown: false

    // Nearly opaque, in the surface colour: with no card under them the
    // buttons and labels sit straight on whatever was on screen, a video
    // included, and the light scrim left them unreadable there.
    Rectangle {
        anchors.fill: parent
        readonly property color v: Theme.c.surface
        color: Qt.rgba(v.r, v.g, v.b, 0.86)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.med } }
        MouseArea { anchors.fill: parent; onClicked: GlobalState.sessionOpen = false }
    }

    // The lock screen's field, faint, over the whole screen.
    DotField {
        anchors.fill: parent
        step: Theme.px(22)
        baseAlpha: 0.14
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.slow } }
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: GlobalState.sessionOpen = false
        Keys.onLeftPressed: win.pick = win.pick <= 0 ? win.actions.length - 1 : win.pick - 1
        Keys.onRightPressed: win.pick = (win.pick + 1) % win.actions.length
        Keys.onTabPressed: win.pick = (win.pick + 1) % win.actions.length
        Keys.onReturnPressed: if (win.pick >= 0) win.trigger(win.pick)
        Keys.onEnterPressed: if (win.pick >= 0) win.trigger(win.pick)
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Theme.px(44)

        // ── The time, as the lock screen draws it ─────────────────────
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Theme.px(16)
            opacity: win.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.slow } }

            DotClock {
                Layout.alignment: Qt.AlignHCenter
                text: Time.hhmm
                dot: Theme.px(9)
                gap: Theme.px(4)
            }
            NLabel {
                Layout.alignment: Qt.AlignHCenter
                text: (Time.dateLong + "  ·  up " + Sys.prettyUptime()).toUpperCase().split("").join(" ")
                font.pixelSize: Theme.px(12)
                font.letterSpacing: 0
            }
        }

        // ── The five ──────────────────────────────────────────────────
        RowLayout {
            id: row
            Layout.alignment: Qt.AlignHCenter
            spacing: Theme.px(28)

            Repeater {
                model: win.actions

                ColumnLayout {
                    id: btn
                    required property var modelData
                    required property int index
                    readonly property bool waiting: win.armed === index
                    readonly property bool hot: bma.containsMouse || win.pick === index
                    spacing: Theme.px(12)

                    // Rising in turn as the menu opens.
                    opacity: win.shown ? 1 : 0
                    transform: Translate { y: win.shown ? 0 : Theme.px(18) }
                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation { duration: 50 * btn.index }
                            NumberAnimation { duration: Theme.med; easing.type: Theme.ease }
                        }
                    }

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: Theme.px(96)
                        implicitHeight: implicitWidth

                        // Armed: a ring of dots that empties as the
                        // second press stops being on offer.
                        Repeater {
                            model: 32
                            Rectangle {
                                required property int index
                                readonly property real a: index / 32 * Math.PI * 2 - Math.PI / 2
                                readonly property real r: Theme.px(56)
                                visible: btn.waiting
                                width: Theme.px(4); height: width; radius: width / 2
                                x: parent.width / 2 + Math.cos(a) * r - width / 2
                                y: parent.height / 2 + Math.sin(a) * r - height / 2
                                color: index / 32 < win.armLeft ? Theme.c.red : Theme.c.onFaint
                            }
                        }

                        Rectangle {
                            id: plate
                            anchors.centerIn: parent
                            width: parent.width
                            height: width
                            radius: width / 2
                            color: btn.waiting ? Theme.c.red : (btn.hot ? Theme.c.on : Theme.c.surface2)
                            border.width: btn.waiting || btn.hot ? 0 : 1
                            border.color: Theme.c.outline
                            scale: bma.pressed ? 0.93 : (btn.hot ? 1.06 : 1)
                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                            Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Theme.ease } }

                            NIcon {
                                anchors.centerIn: parent
                                text: btn.modelData.icon
                                size: Theme.px(32)
                                color: btn.waiting ? Theme.c.onAccent : (btn.hot ? Theme.c.surface : Theme.c.on)
                            }
                        }

                        MouseArea {
                            id: bma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: if (containsMouse) win.pick = -1
                            onClicked: win.trigger(btn.index)
                        }
                    }

                    NLabel {
                        Layout.alignment: Qt.AlignHCenter
                        text: btn.waiting ? "A G A I N" : btn.modelData.label.toUpperCase().split("").join(" ")
                        color: btn.waiting ? Theme.c.red : Theme.c.on
                    }
                }
            }
        }

        NLabel {
            Layout.alignment: Qt.AlignHCenter
            opacity: win.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.slow } }
            color: win.armed >= 0 ? Theme.c.red : Theme.c.onDim
            text: win.armed >= 0 ? "P R E S S   A G A I N   T O   C O N F I R M"
                : "← →   T O   C H O O S E   ·   E S C   T O   C A N C E L"
        }
    }
}
