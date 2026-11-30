import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "../components"
import "../components/widgets"
import "../services"

// The shell's own lock screen, on ext-session-lock.
//
// One surface per monitor, all reading the same Lock singleton, so the
// attempt and the failure are the same everywhere. The compositor keeps
// these surfaces on screen even if the shell dies, which is what makes
// this safe to run: a crash leaves you locked out of the desktop, never
// let in.
Scope {
    id: root

    function checkLock(): void {
        Lock.secure = session.secure;
        if (Lock.locked && !session.locked)
            Lock.compositorReleased();
    }

    PersistentProperties {
        id: persisted
        reloadableId: "lockState"
        property bool locked: false
        onReloaded: {
            Lock.locked = persisted.locked;
            Qt.callLater(root.checkLock);
        }
    }

    Connections {
        target: Lock
        function onLockedChanged(): void {
            persisted.locked = Lock.locked;
            Qt.callLater(root.checkLock);
        }
    }

    WlSessionLock {
        id: session
        locked: Lock.locked

        onSecureStateChanged: {
            Lock.secure = session.secure;
            if (!session.secure && Lock.locked)
                Qt.callLater(Lock.compositorReleased);
        }

        surface: WlSessionLockSurface {
            id: pane
            color: Theme.c.surface

            // Nothing shows through: the desktop behind is never revealed,
            // not even for the frame before the wallpaper decodes.
            Rectangle {
                anchors.fill: parent
                color: Theme.c.surface
            }

            readonly property bool onWallpaper: Config.lockBackground === "wallpaper"

            Image {
                anchors.fill: parent
                visible: pane.onWallpaper
                source: pane.onWallpaper
                    ? Wallpapers.wallpaperUrlFor(pane.screen?.name ?? "", pane.screen?.width ?? 0,
                                                 pane.screen?.height ?? 0)
                    : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
            }

            // Over a wallpaper the veil is a gradient across the left of
            // the screen and not a flat wash over all of it. Everything
            // that has to be read sits in that band, so the picture stays
            // a picture on the two thirds where nothing is written.
            Rectangle {
                anchors.fill: parent
                visible: pane.onWallpaper
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0;  color: Qt.rgba(0, 0, 0, 0.82) }
                    GradientStop { position: 0.30; color: Qt.rgba(0, 0, 0, 0.62) }
                    GradientStop { position: 0.62; color: Qt.rgba(0, 0, 0, 0.12) }
                    GradientStop { position: 1.0;  color: Qt.rgba(0, 0, 0, 0.0) }
                }
            }

            // The dot field is the black look. Laid over a photograph it
            // reads as dirt on the lens rather than as a panel.
            DotField {
                anchors.fill: parent
                visible: !pane.onWallpaper
                step: Theme.px(22)
                dotRadius: Theme.px(1)
                baseAlpha: 0.16
            }

            // Keyboard goes here. A real TextInput rather than raw key
            // handling, so backspace, ctrl+u, held keys and dead keys all
            // behave; its own text is never drawn.
            TextInput {
                id: sink
                anchors.fill: parent
                focus: true
                activeFocusOnPress: false
                echoMode: TextInput.Password
                color: "transparent"
                selectionColor: "transparent"
                selectedTextColor: "transparent"
                cursorVisible: false
                enabled: !Lock.busy

                onTextChanged: {
                    if (text !== Lock.secret)
                        Lock.secret = text;
                }

                Connections {
                    target: Lock
                    function onSecretChanged(): void {
                        if (sink.text !== Lock.secret)
                            sink.text = Lock.secret;
                    }
                }

                Keys.onPressed: (event) => {
                    if (event.matches(StandardKey.Paste)
                        || (event.key === Qt.Key_Insert && (event.modifiers & Qt.ShiftModifier))) {
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        Lock.submit();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        Lock.clear();
                        event.accepted = true;
                    }
                }

                // The compositor can hand focus to another surface on a
                // monitor change; take it back rather than swallowing keys.
                Timer {
                    interval: 400
                    repeat: true
                    running: Lock.locked
                    onTriggered: if (!sink.activeFocus) sink.forceActiveFocus()
                }
            }

            // Everything lives in one band down the left, like a phone
            // stood on its side: the time at the top, your widgets under
            // it, the field at the bottom. Over a photograph the veil
            // covers exactly that band and the subject stays untouched.
            property bool arrived: false
            Component.onCompleted: Qt.callLater(() => pane.arrived = true)

            readonly property real band: Math.max(Theme.px(64), width * 0.065)

            // ── Time, top left ───────────────────────────────────────
            ColumnLayout {
                id: timeBlock
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: pane.band
                anchors.topMargin: Math.max(Theme.px(56), pane.height * 0.08)
                spacing: 0

                DisplayText {
                    Layout.alignment: Qt.AlignLeft
                    text: Time.hhmm
                    size: Theme.px(132)
                }

                NLabel {
                    Layout.alignment: Qt.AlignLeft
                    Layout.topMargin: Theme.px(4)
                    // Spaced by inserting the gaps rather than with
                    // letterSpacing, which also pads the last glyph.
                    text: Time.dateLong.toUpperCase().split("").join(" ")
                    font.pixelSize: Theme.px(14)
                    font.letterSpacing: 0
                }
            }

            // ── Widgets, left, between the time and the field ────────
            // Chosen in the Nothing Launcher's Lock tab (or Settings >
            // Screen > Lock). Disabled as a whole: nothing in here may
            // take a click or a key from the password field, so the same
            // widgets as the desktop are safe here only as pictures.
            Item {
                id: widgetBand
                anchors.left: parent.left
                anchors.leftMargin: pane.band
                anchors.top: timeBlock.bottom
                anchors.topMargin: Theme.px(34)
                anchors.bottom: authBlock.top
                anchors.bottomMargin: Theme.px(34)
                width: Theme.z.widgets
                enabled: false
                // A list longer than the screen is cut at the last whole
                // widget rather than sliding under the field.
                clip: true

                Flow {
                    id: lockStack
                    width: parent.width
                    spacing: Theme.gap

                    Repeater {
                        model: Config.lockWidgets

                        WidgetView {
                            id: lw
                            required property string modelData
                            required property int index
                            widget: modelData
                            width: lw.empty ? 0 : WidgetRegistry.width(modelData)
                            height: lw.empty ? 0 : WidgetRegistry.height(modelData)
                            visible: width > 0
                            // Lit one after another as the lock comes up.
                            // A widget that would run past the field is
                            // kept dark rather than shown cut in half
                            // (opacity, not visible: hiding it would move
                            // the next one up and bounce the Flow).
                            opacity: pane.arrived && lw.y + lw.height <= widgetBand.height ? 1 : 0
                            Behavior on opacity {
                                SequentialAnimation {
                                    PauseAnimation { duration: 80 * lw.index }
                                    NumberAnimation { duration: Theme.slow; easing.type: Theme.ease }
                                }
                            }
                        }
                    }
                }
            }

            // ── The secret, bottom left ──────────────────────────────
            ColumnLayout {
                id: authBlock
                anchors.left: parent.left
                anchors.leftMargin: pane.band
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(Theme.px(56), pane.height * 0.08)
                width: Math.min(Theme.px(430), parent.width - Theme.px(96))
                spacing: 0

                Rectangle {
                    Layout.alignment: Qt.AlignLeft
                    Layout.topMargin: 0
                    width: Theme.px(7)
                    height: width
                    radius: width / 2
                    color: Theme.c.red
                }

                // ── The secret ───────────────────────────────────────
                Rectangle {
                    id: field
                    Layout.alignment: Qt.AlignLeft
                    Layout.topMargin: Theme.px(26)
                    implicitWidth: Theme.px(292)
                    implicitHeight: Theme.px(46)
                    radius: Theme.px(14)
                    color: Theme.c.surface2
                    border.width: 1
                    border.color: Lock.failed ? Theme.c.red : Theme.c.outline
                    clip: true

                    Behavior on border.color { ColorAnimation { duration: Theme.fast } }

                    NLabel {
                        anchors.centerIn: parent
                        visible: Lock.secret.length === 0 && !Lock.busy
                        font.pixelSize: Theme.px(13)
                        text: "PASSWORD"
                        color: Theme.c.onFaint
                    }

                    PassDots {
                        anchors.centerIn: parent
                        count: Lock.secret.length
                        alarm: Lock.failed
                        visible: !Lock.busy
                    }

                    // Checking: a single travelling dot, no spinner.
                    Rectangle {
                        id: pulse
                        visible: Lock.busy
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.px(6)
                        height: width
                        radius: width / 2
                        color: Theme.c.red

                        SequentialAnimation on x {
                            running: Lock.busy
                            loops: Animation.Infinite
                            NumberAnimation {
                                from: Theme.px(20); to: field.width - Theme.px(26)
                                duration: 620; easing.type: Easing.InOutQuad
                            }
                            NumberAnimation {
                                from: field.width - Theme.px(26); to: Theme.px(20)
                                duration: 620; easing.type: Easing.InOutQuad
                            }
                        }
                    }

                    // Shake on refusal, the one animation worth having.
                    //
                    // Through a transform, never by animating x: the field
                    // is placed by the ColumnLayout, so ending the shake at
                    // x = 0 parked it at the left edge of the column rather
                    // than back in the centre. A transform offsets the
                    // painting and leaves the layout's placement alone.
                    transform: Translate { id: nudge }

                    SequentialAnimation {
                        id: refuse
                        NumberAnimation { target: nudge; property: "x"; to: Theme.px(9); duration: 45 }
                        NumberAnimation { target: nudge; property: "x"; to: -Theme.px(9); duration: 90 }
                        NumberAnimation { target: nudge; property: "x"; to: Theme.px(5); duration: 90 }
                        NumberAnimation { target: nudge; property: "x"; to: 0; duration: 60 }
                    }

                    Connections {
                        target: Lock
                        function onShakeChanged(): void { refuse.restart(); }
                    }
                }

                NLabel {
                    Layout.alignment: Qt.AlignLeft
                    Layout.topMargin: Theme.px(10)
                    text: Lock.notice !== "" ? Lock.notice.toUpperCase() : Quickshell.env("USER")
                    font.pixelSize: Theme.px(13)
                    color: Lock.notice !== "" ? Theme.c.red : Theme.c.onFaint
                }

                // ── Fingerprint ──────────────────────────────────────
                // Only when the machine has a reader with something
                // enrolled, so this row simply does not exist elsewhere.
                RowLayout {
                    Layout.alignment: Qt.AlignLeft
                    Layout.topMargin: Theme.px(16)
                    visible: Lock.fingerprint && !Lock.busy
                    spacing: Theme.px(8)

                    NIcon {
                        text: "󰈷"
                        size: Theme.px(15)
                        // The accent while the reader is listening: it is a
                        // live affordance, not a caption.
                        color: Theme.c.red

                        SequentialAnimation on opacity {
                            running: Lock.fingerprint && !Lock.busy
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 1100; easing.type: Easing.InOutQuad }
                            NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutQuad }
                        }
                    }

                    NLabel {
                        text: Lock.fingerNotice !== ""
                            ? Lock.fingerNotice.toUpperCase()
                            : "OR TOUCH THE SENSOR"
                        font.pixelSize: Theme.px(12)
                        color: Theme.c.red
                        elide: Text.ElideRight
                        Layout.maximumWidth: Theme.px(280)
                    }
                }
            }

            // ── Session and status, bottom right ─────────────────────
            ColumnLayout {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: Math.max(Theme.px(48), parent.width * 0.05)
                anchors.bottomMargin: Math.max(Theme.px(56), pane.height * 0.08)
                spacing: Theme.px(12)

            // ── Session chips ────────────────────────────────────
            // In the corner, away from the clock. They arm an intent that
            // expires and asks for confirmation once PAM has said yes, so
            // they are not controls anyone can press to get anywhere.
            RowLayout {
                spacing: Theme.px(14)

                Repeater {
                    model: [
                        { id: "logout",   icon: "󰗽" },
                        { id: "reboot",   icon: "󰜉" },
                        { id: "poweroff", icon: "󰐥" }
                    ]

                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool armed: Lock.action === chip.modelData.id

                        implicitWidth: Theme.px(46)
                        implicitHeight: Theme.px(40)
                        radius: Theme.px(13)
                        color: chip.armed ? Theme.c.surface3 : Theme.c.surface2
                        border.width: 1
                        border.color: chip.armed ? Theme.c.red : Theme.c.outline

                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.fast } }

                        NIcon {
                            anchors.centerIn: parent
                            text: chip.modelData.icon
                            size: Theme.px(23)
                            color: chip.armed ? Theme.c.red : Theme.c.onDim
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Lock.arm(chip.modelData.id);
                                sink.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            NLabel {
                Layout.alignment: Qt.AlignRight
                font.pixelSize: Theme.px(12)
                // Only when something is armed. "PASSWORD REQUIRED" said
                // nothing anyone needed, and sitting outside the veil it
                // was unreadable anyway. Armed, it is red and it matters.
                visible: Lock.action !== ""
                text: {
                    switch (Lock.action) {
                    case "logout":   return "CONFIRM LOG OUT AFTER UNLOCK";
                    case "reboot":   return "CONFIRM RESTART AFTER UNLOCK";
                    case "poweroff": return "CONFIRM SHUT DOWN AFTER UNLOCK";
                    default:         return "";
                    }
                }
                color: Theme.c.red
            }
            }
        }
    }

    // Only once PAM said yes.
    Connections {
        target: Lock
        function onGranted(action: string): void {
            Lock.locked = false;
            Lock.reset();
            if (action !== "") {
                Lock.pendingAction = action;
                GlobalState.sessionOpen = true;
            }
        }
    }
}
