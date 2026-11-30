import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "../components"
import "../components/glyph/draw.js" as Draw

// One veil per screen, on top of everything else, lifted the instant the
// shell starts. Everything underneath is already in place and drawn -
// Bar, Dock, the widgets - this only decides when it may be seen.
//
// Two ways out:
//   - The first start of a session gets the boot screen: NOTHING printed
//     dot by dot in the Glyph's own letters, a greeting for the time of
//     day, then a wave of dots from the centre and the veil dissolves.
//     The splash the machine itself no longer has (Plymouth is gone),
//     drawn where it cannot break booting.
//   - A reload (editing the config) only gets the quick sweep: nobody
//     wants a boot screen every time a file is saved.
PanelWindow {
    id: win
    required property var modelData

    screen: modelData
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nothing-boot"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors { top: true; bottom: true; left: true; right: true }

    // Only what is still covered takes clicks.
    mask: Region { item: veil.opacity > 0.05 ? veil : null }

    // Survives reloads, not a new session: restored before callLater runs.
    PersistentProperties {
        id: persisted
        reloadableId: "boot-" + (win.modelData?.name ?? "")
        property bool booted: false
    }

    Component.onCompleted: Qt.callLater(() => {
        if (persisted.booted) {
            sweep.start();
        } else {
            persisted.booted = true;
            boot.start();
        }
    })

    Rectangle {
        id: veil
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: parent.width
        color: Theme.c.surface

        DotField {
            id: field
            anchors.fill: parent
            step: Theme.px(22)
            baseAlpha: 0.12
        }

        Column {
            id: mark
            anchors.centerIn: parent
            spacing: Theme.px(26)
            opacity: 0

            DotMatrix {
                id: word
                anchors.horizontalCenter: parent.horizontalCenter
                // NOTHING in the 3x5 letters, a dot's gap between them.
                pattern: {
                    const rows = ["", "", "", "", ""];
                    const s = "NOTHING";
                    for (let i = 0; i < s.length; i++) {
                        const g = Draw.SMALL[s[i]];
                        for (let r = 0; r < 5; r++)
                            rows[r] += (i > 0 ? "0" : "") + g[r];
                    }
                    return rows;
                }
                dot: Theme.px(12)
                gap: Theme.px(5)
                offColor: Theme.c.onFaint
                offOpacity: 0.3
                reveal: 0
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.px(10)
                opacity: 0
                id: hello

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.px(7); height: width; radius: width / 2
                    color: Theme.c.red
                }
                NLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Theme.px(13)
                    color: Theme.c.onDim
                    text: {
                        const h = new Date().getHours();
                        const part = h < 5 ? "GOOD NIGHT" : h < 12 ? "GOOD MORNING"
                                   : h < 18 ? "GOOD AFTERNOON" : "GOOD EVENING";
                        const who = (Quickshell.env("USER") ?? "").toUpperCase();
                        return (who ? part + ", " + who : part).split("").join(" ");
                    }
                }
            }
        }
    }

    // ── Session start ────────────────────────────────────────────────
    SequentialAnimation {
        id: boot
        NumberAnimation { target: mark; property: "opacity"; to: 1; duration: 120 }
        NumberAnimation { target: word; property: "reveal"; to: 1; duration: 820; easing.type: Easing.InOutQuad }
        NumberAnimation { target: hello; property: "opacity"; to: 1; duration: 320 }
        PauseAnimation { duration: 520 }
        ScriptAction { script: field.ripple(veil.width / 2, veil.height / 2) }
        ParallelAnimation {
            NumberAnimation { target: mark; property: "scale"; to: 1.06; duration: 520; easing.type: Easing.InQuad }
            NumberAnimation { target: mark; property: "opacity"; to: 0; duration: 380; easing.type: Easing.InQuad }
            SequentialAnimation {
                PauseAnimation { duration: 160 }
                NumberAnimation { target: veil; property: "opacity"; to: 0; duration: 560; easing.type: Easing.OutQuad }
            }
        }
    }

    // ── Reload ───────────────────────────────────────────────────────
    SequentialAnimation {
        id: sweep
        PauseAnimation { duration: 80 }
        NumberAnimation { target: veil; property: "width"; to: 0; duration: 650; easing.type: Theme.ease }
    }

    // However either might fail, the desktop must not stay hidden: a
    // stuck veil is a far worse bug than a missing animation.
    Timer {
        interval: 5000
        running: true
        onTriggered: { veil.opacity = 0; veil.width = 0; }
    }
}
