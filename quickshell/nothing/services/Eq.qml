pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// A PipeWire parametric equalizer, ten ISO bands. Settings > Sound's own
// header says "nothing is written to a file, and Pipewire (WirePlumber)
// remembers the defaults itself" - this is the one exception, because
// libpipewire-module-parametric-equalizer has nowhere else to read band
// gains from but a file.
//
// Enabling the module or changing a band needs it reloaded, and
// PipeWire only reads its own context.modules at its own startup -
// confirmed against the module's man page and pw-cli's own docs before
// writing this, rather than assumed: there is no hot-reload for a
// conf.d drop-in, and pw-cli load-module's modules live in pw-cli's own
// process, not the running session, so that is not a shortcut either.
// apply() therefore restarts pipewire, pipewire-pulse and wireplumber -
// a few seconds of silence on whatever is playing - which is why
// nothing here calls it on its own. Only Settings > Sound > Equalizer's
// own Apply button does.
//
// The module creates its own virtual sink; it does not wrap the
// default one. Picking "Nought EQ" from the existing output list
// (SinkList, the same one every other device already uses) is what
// actually routes audio through it - no new routing code needed here.
Singleton {
    id: root

    readonly property string filterPath:
        (Quickshell.env("HOME") ?? "") + "/.config/nothing/eq-filter.txt"
    readonly property string confPath:
        (Quickshell.env("HOME") ?? "") + "/.config/pipewire/pipewire.conf.d/nought-eq.conf"
    readonly property string script: Quickshell.shellPath("../../scripts/eq-file.py")

    property bool applying: false
    property string fault: ""

    // What PipeWire is running, so the page can say when the bands on
    // screen are not it yet. Taken from the config once it has loaded
    // (it was applied last session), then from every successful apply.
    property var appliedBands: null
    property bool appliedEnabled: false
    property var pending: null
    readonly property bool dirty: {
        const a = root.appliedBands;
        if (a === null)
            return false;
        const b = Config.eqBands ?? [];
        return Config.eqEnabled !== root.appliedEnabled
            || b.length !== a.length || b.some((g, i) => g !== a[i]);
    }
    Timer {
        interval: 1500
        running: true
        onTriggered: {
            if (root.appliedBands === null) {
                root.appliedBands = (Config.eqBands ?? []).slice();
                root.appliedEnabled = Config.eqEnabled;
            }
        }
    }

    readonly property string dropin: `context.modules = [
{   name = libpipewire-module-parametric-equalizer
    args = {
        equalizer.filepath = "${root.filterPath}"
        equalizer.description = "Nought EQ"
        capture.props = { node.name = "Nought EQ" }
        playback.props = { node.name = "Nought EQ Out" node.passive = true }
    }
}
]
`

    function apply(): void {
        root.fault = "";
        const bands = Config.eqBands ?? [];
        if (bands.length !== 10) {
            root.fault = "eqBands is not ten values; Settings > Appearance > Reset settings fixes this";
            return;
        }
        root.applying = true;
        root.pending = { bands: bands.slice(), enabled: Config.eqEnabled };
        builder.running = false;
        builder.command = ["python3", "-I", root.script].concat(bands.map(g => String(g)));
        builder.running = true;
    }

    NProcess {
        id: builder
        label: "eq build"
        quiet: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") {
                    root.applying = false;
                    root.fault = "eq-file.py refused these bands";
                    return;
                }
                writer.running = false;
                writer.command = ["sh", "-c",
                    'set -e'
                    + ' && mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"'
                    + ' && mkdir -p "$(dirname "$3")"'
                    + ' && if [ "$4" = "1" ]; then printf "%s" "$5" > "$3"; else rm -f "$3"; fi'
                    + ' && systemctl --user restart wireplumber pipewire pipewire-pulse',
                    "eq-apply", root.filterPath, text, root.confPath,
                    Config.eqEnabled ? "1" : "0", root.dropin];
                writer.running = true;
            }
        }
    }

    NProcess {
        id: writer
        label: "eq apply"
        onExited: (code) => {
            root.applying = false;
            root.fault = code === 0 ? "" : "could not write the filter file or restart audio";
            if (code === 0 && root.pending) {
                root.appliedBands = root.pending.bands;
                root.appliedEnabled = root.pending.enabled;
            }
            root.pending = null;
        }
    }
}
