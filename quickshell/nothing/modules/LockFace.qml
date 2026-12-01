import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import ".."
import "../components"
import "../components/widgets"
import "../services"

// What the lock screen shows, apart from the session lock itself: the
// real lock surface (LockScreen.qml) and the preview (SUPER+L look, no
// lock) both draw this, so the preview can never disagree with the lock.
//
// With `preview` set it is inert: no key reaches PAM, no chip arms.
Rectangle {
    id: face
    property var screen: null
    property bool preview: false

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
        visible: face.onWallpaper
        source: face.onWallpaper
            ? Wallpapers.wallpaperUrlFor(face.screen?.name ?? "", face.screen?.width ?? 0,
                                         face.screen?.height ?? 0)
            : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
    }

    // Over a wallpaper the veil is a band down the middle, under the
    // time and the field, fading out toward both sides so the picture
    // stays a picture where nothing is written.
    //
    // In the surface colour, not black: in the light and manga themes the
    // ink is black, and a black veil put the clock in the dark.
    Rectangle {
        id: veil
        readonly property color v: Theme.c.surface
        anchors.fill: parent
        visible: face.onWallpaper
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.15; color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.0) }
            GradientStop { position: 0.35; color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.6) }
            GradientStop { position: 0.5;  color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.78) }
            GradientStop { position: 0.65; color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.6) }
            GradientStop { position: 0.85; color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.0) }
        }
    }

    // A lighter veil on the right, under the widgets, for the ones that
    // draw no card of their own (the bare clock).
    Rectangle {
        anchors.fill: parent
        visible: face.onWallpaper && Config.lockWidgets.length > 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.55; color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.0) }
            GradientStop { position: 0.80; color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.35) }
            GradientStop { position: 1.0;  color: Qt.rgba(veil.v.r, veil.v.g, veil.v.b, 0.6) }
        }
    }

    // The dot field is the black look. Laid over a photograph it
    // reads as dirt on the lens rather than as a panel.
    DotField {
        anchors.fill: parent
        visible: !face.onWallpaper
        step: Theme.px(22)
        dotRadius: Theme.px(1)
        baseAlpha: 0.16
    }

    // ── Coming in and going out ──────────────────────────────
    // In: a wave of dots from the centre, the time printed dot by
    // dot, then the rest rising into place. Out (`leaving`, set by
    // LockScreen once PAM said yes): the time un-prints and the rest
    // sinks away before the lock actually lets go.
    property bool leaving: false
    property real clockReveal: 0
    property real contentIn: 0

    DotField {
        id: introField
        anchors.fill: parent
        dotColor: Theme.c.on
        step: Theme.px(18)
        dotRadius: Theme.px(1.3)
        baseAlpha: 0
        visible: baseAlpha > 0.01
    }

    function enter(): void {
        introField.ripple(face.width / 2, face.height / 2);
        enterAnim.start();
    }

    ParallelAnimation {
        id: enterAnim
        SequentialAnimation {
            NumberAnimation { target: introField; property: "baseAlpha"; to: 0.85; duration: 140; easing.type: Easing.OutQuad }
            NumberAnimation { target: introField; property: "baseAlpha"; to: 0; duration: 900; easing.type: Easing.OutQuad }
        }
        SequentialAnimation {
            PauseAnimation { duration: 120 }
            NumberAnimation { target: face; property: "clockReveal"; to: 1; duration: 720; easing.type: Easing.InOutQuad }
        }
        SequentialAnimation {
            PauseAnimation { duration: 300 }
            NumberAnimation { target: face; property: "contentIn"; to: 1; duration: 520; easing.type: Easing.OutCubic }
        }
    }

    onLeavingChanged: if (face.leaving) {
        enterAnim.stop();
        face.arrived = false;   // the widgets fade with it
        introField.ripple(face.width / 2, face.height / 2);
        leaveAnim.start();
    }

    ParallelAnimation {
        id: leaveAnim
        NumberAnimation { target: face; property: "clockReveal"; to: 0; duration: 380; easing.type: Easing.InQuad }
        NumberAnimation { target: face; property: "contentIn"; to: 0; duration: 300; easing.type: Easing.InQuad }
        SequentialAnimation {
            NumberAnimation { target: introField; property: "baseAlpha"; to: 0.6; duration: 120 }
            NumberAnimation { target: introField; property: "baseAlpha"; to: 0; duration: 300 }
        }
    }

    // Keyboard goes here. A real TextInput rather than raw key
    // handling, so backspace, ctrl+u, held keys and dead keys all
    // behave; its own text is never drawn.
    TextInput {
        id: sink
        anchors.fill: parent
        focus: !face.preview
        activeFocusOnPress: false
        echoMode: TextInput.Password
        color: "transparent"
        selectionColor: "transparent"
        selectedTextColor: "transparent"
        cursorVisible: false
        enabled: !Lock.busy && !face.preview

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
            running: Lock.locked && !face.preview
            onTriggered: if (!sink.activeFocus) sink.forceActiveFocus()
        }
    }

    // The time and the field sit together in the middle, the widgets
    // in a column down the right, above the session chips.
    property bool arrived: false

    // Notifications since this face went up (the lock), per app, busiest
    // first, at most five apps.
    readonly property date since: new Date()
    readonly property var missed: {
        const per = {};
        for (const n of Notifs.history) {
            if (face.preview ? n.seen : n.time < face.since)
                continue;
            const app = String(n.appName || "app");
            per[app] = (per[app] ?? 0) + 1;
        }
        return Object.keys(per).map(app => ({ app: app, count: per[app] }))
            .sort((a, b) => b.count - a.count).slice(0, 5);
    }
    Component.onCompleted: Qt.callLater(() => { face.arrived = true; face.enter(); })


    // ── Time, centre ─────────────────────────────────────────
    // The time and the field are one group in the middle of the
    // screen, the time just above the field, rather than pinned to
    // opposite corners.
    readonly property real groupGap: Theme.px(40)
    ColumnLayout {
        id: timeBlock
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((face.height - timeBlock.height - face.groupGap - authBlock.height) / 2)
        spacing: 0

        // The Glyph's own digits, ghost grid and all.
        DotClock {
            Layout.alignment: Qt.AlignHCenter
            reveal: face.clockReveal
            text: Time.hhmm
            dot: Theme.px(13)
            gap: Theme.px(5)
        }

        NLabel {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Theme.px(18)
            opacity: face.contentIn
            // Spaced by inserting the gaps rather than with
            // letterSpacing, which also pads the last glyph.
            text: Time.dateLong.toUpperCase().split("").join(" ")
            font.pixelSize: Theme.px(14)
            font.letterSpacing: 0
        }

        // ── What came in while you were away ─────────────────
        // Which app and how many, never what it said: the lock is
        // for anyone walking past. Since the lock went up; in the
        // preview, whatever is still unread.
        Row {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Theme.px(16)
            visible: face.missed.length > 0
            opacity: face.contentIn
            spacing: Theme.px(6)

            Repeater {
                model: face.missed

                Rectangle {
                    id: chip
                    required property var modelData
                    required property int index
                    width: chipRow.implicitWidth + Theme.px(22)
                    height: Theme.px(26)
                    radius: height / 2
                    color: Theme.c.surface2
                    border.width: 1
                    border.color: Theme.c.outline
                    opacity: face.arrived ? 1 : 0
                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation { duration: 60 * chip.index }
                            NumberAnimation { duration: Theme.slow }
                        }
                    }

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: Theme.px(7)
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(5); height: width; radius: width / 2
                            color: Theme.c.red
                        }
                        NLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.app
                            color: Theme.c.on
                        }
                        NLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: chip.modelData.count > 1
                            text: chip.modelData.count
                            color: Theme.c.red
                        }
                    }
                }
            }
        }
    }

    // ── Widgets, right, from the top down to the session chips ─
    // Chosen in the Nothing Launcher's Lock tab (or Settings >
    // Screen > Lock). Disabled as a whole: nothing in here may
    // take a click or a key from the password field, so the same
    // widgets as the desktop are safe here only as pictures.
    Item {
        id: widgetBand
        anchors.right: parent.right
        anchors.rightMargin: sessionBlock.anchors.rightMargin
        anchors.top: parent.top
        anchors.topMargin: Math.max(Theme.px(56), face.height * 0.08)
        anchors.bottom: sessionBlock.top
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
            // Hugs the screen edge: a lone square widget sits on the
            // right, not adrift in the middle of the column.
            layoutDirection: Qt.RightToLeft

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
                    opacity: face.arrived && lw.y + lw.height <= widgetBand.height ? 1 : 0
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

    // ── The secret, right under the time ─────────────────────
    ColumnLayout {
        id: authBlock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: timeBlock.bottom
        anchors.topMargin: face.groupGap
        width: Math.min(Theme.px(430), parent.width - Theme.px(96))
        opacity: face.contentIn
        transform: Translate { y: (1 - face.contentIn) * Theme.px(14) }
        spacing: 0

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 0
            width: Theme.px(7)
            height: width
            radius: width / 2
            color: Theme.c.red
        }

        // ── The secret ───────────────────────────────────────
        Rectangle {
            id: field
            Layout.alignment: Qt.AlignHCenter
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
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Theme.px(10)
            text: Lock.notice !== "" ? Lock.notice.toUpperCase() : Quickshell.env("USER")
            font.pixelSize: Theme.px(13)
            color: Lock.notice !== "" ? Theme.c.red : Theme.c.onFaint
        }

        // ── Fingerprint ──────────────────────────────────────
        // Only when the machine has a reader with something
        // enrolled, so this row simply does not exist elsewhere.
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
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

    // ── Now playing, bottom left ─────────────────────────────
    // The one control the lock lets through: play, pause, skip. Every
    // press hands the keyboard straight back to the password field, and
    // in the preview the buttons do nothing.
    Rectangle {
        id: nowPlaying
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.max(Theme.px(48), parent.width * 0.05)
        anchors.bottomMargin: Math.max(Theme.px(56), face.height * 0.08)
        visible: Player.active
        opacity: face.contentIn
        width: Math.min(Theme.px(380), npRow.implicitWidth + Theme.px(16))
        height: Theme.px(56)
        radius: height / 2
        color: Theme.c.surface2
        border.width: 1
        border.color: Theme.c.outline

        function act(f: var): void {
            if (!face.preview) f();
            sink.forceActiveFocus();
        }

        RowLayout {
            id: npRow
            anchors.fill: parent
            anchors.leftMargin: Theme.px(8)
            anchors.rightMargin: Theme.px(8)
            spacing: Theme.px(10)

            // The cover, round, spinning slowly while it plays.
            Item {
                implicitWidth: Theme.px(40); implicitHeight: implicitWidth
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.c.surface3
                    visible: cover.status !== Image.Ready
                    NIcon { anchors.centerIn: parent; text: "󰝚"; size: Theme.z.iconM; color: Theme.c.onFaint }
                }
                Image {
                    id: cover
                    anchors.fill: parent
                    source: Player.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(80, 80)
                    visible: false
                    layer.enabled: true
                }
                Rectangle { id: coverMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: parent
                    source: cover
                    maskEnabled: true
                    maskSource: coverMask
                    visible: cover.status === Image.Ready
                    RotationAnimation on rotation {
                        from: 0; to: 360; duration: 12000
                        loops: Animation.Infinite
                        running: Player.playing && face.visible
                    }
                }
            }

            ColumnLayout {
                Layout.maximumWidth: Theme.px(190)
                spacing: 0
                NText {
                    Layout.fillWidth: true
                    text: Player.cleanTitle
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                NText {
                    Layout.fillWidth: true
                    text: Player.subtitle
                    color: Theme.c.onDim
                    font.pixelSize: Theme.f.small
                    elide: Text.ElideRight
                }
            }

            CircleButton {
                icon: "󰒮"; size: Theme.px(30)
                enabled: Player.canPrev
                opacity: enabled ? 1 : 0.35
                onActivated: nowPlaying.act(() => Player.previous())
            }
            Rectangle {
                implicitWidth: Theme.px(36); implicitHeight: implicitWidth
                radius: width / 2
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
                    onClicked: nowPlaying.act(() => Player.playPause())
                }
            }
            CircleButton {
                icon: "󰒭"; size: Theme.px(30)
                enabled: Player.canNext
                opacity: enabled ? 1 : 0.35
                onActivated: nowPlaying.act(() => Player.next())
            }
        }
    }

    // ── Session and status, bottom right ─────────────────────
    ColumnLayout {
        id: sessionBlock
        opacity: face.contentIn
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Math.max(Theme.px(48), parent.width * 0.05)
        anchors.bottomMargin: Math.max(Theme.px(56), face.height * 0.08)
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
                        if (face.preview) return;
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
