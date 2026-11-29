pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Keeps Config.accent in step with the wallpaper, the way most
// Material-You-style rices do it, instead of a fixed swatch. Picked out
// by scripts/accent-from-image.py (PIL, no shell-out to a heavier CV
// stack): a quantized palette, scored for vibrant-and-frequent rather
// than just frequent, so a dark photo does not hand back near-black.
//
// Config.accent itself stays the one value every consumer already reads
// (Theme, HyprAccent, the swatches) - this only decides what gets
// written into it, the same way clicking a swatch does, and a swatch
// click turns this back off (see SettingsPageLook.qml).
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("../../scripts/accent-from-image.py")

    function recompute(): void {
        if (!Config.accentAuto)
            return;
        const path = Wallpapers.wallpaperUrl.toString().replace("file://", "");
        if (path === "")
            return;
        reader.running = false;
        reader.command = ["python3", "-I", root.script, path];
        reader.running = true;
    }

    NProcess {
        id: reader
        label: "accent-auto"
        stdout: StdioCollector {
            onStreamFinished: {
                const hex = text.trim().toLowerCase();
                if (!/^#[0-9a-f]{6}$/.test(hex) || hex === Config.accent.toLowerCase())
                    return;
                Config.accent = hex;
                Config.save();
            }
        }
    }

    Timer { id: settle; interval: 150; onTriggered: root.recompute() }

    Connections {
        target: Config
        function onAccentAutoChanged() { if (Config.accentAuto) settle.restart(); }
    }

    Connections {
        target: Wallpapers
        function onWallpaperUrlChanged() { if (Config.accentAuto) settle.restart(); }
    }

    // On startup the wallpaper has not necessarily changed since the
    // last computed accent, so nothing above fires on its own - pick up
    // whatever is on screen right now if auto was left on.
    Component.onCompleted: catchUp.start()

    Timer {
        id: catchUp
        interval: 1500
        onTriggered: if (Config.ready && Config.accentAuto) root.recompute()
    }
}
