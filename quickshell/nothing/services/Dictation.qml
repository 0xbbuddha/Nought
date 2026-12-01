pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Dictation (SUPER+ALT+D, again to stop): the microphone while you talk,
// whisper.cpp on the machine to turn it into text, then the text typed
// into the window that had the focus - and on the clipboard, for the
// windows that refuse typed input. scripts/dictate.sh does the work;
// this keeps the state the pill shows.
Singleton {
    id: root

    // idle | listening | working | done | error
    property string phase: "idle"
    property string message: ""
    property string lastText: ""
    property real startedAt: 0

    readonly property string script: Quickshell.shellPath("../../scripts/dictate.sh")

    function toggle(): void {
        if (root.phase === "listening") root.stop();
        else if (root.phase !== "working") root.start();
    }

    function start(): void {
        root.message = "";
        root.phase = "listening";
        root.startedAt = Date.now();
        recorder.running = false;
        recorder.running = true;
    }

    // Stopping the recorder (SIGTERM) closes the wav; its exit runs the rest.
    function stop(): void {
        recorder.running = false;
    }

    function cancel(): void {
        recorder.cancelled = true;
        recorder.running = false;
    }

    NProcess {
        id: recorder
        property bool cancelled: false
        label: "dictate record"
        quiet: true
        command: [root.script, "record"]
        onExited: {
            if (recorder.cancelled) {
                recorder.cancelled = false;
                root.phase = "idle";
                return;
            }
            root.phase = "working";
            transcriber.running = false;
            transcriber.running = true;
        }
    }

    NProcess {
        id: transcriber
        label: "dictate transcribe"
        quiet: true
        command: [root.script, "transcribe"]
        stdout: StdioCollector {
            onStreamFinished: transcriber.text = text.trim()
        }
        property string text: ""
        onExited: (code) => {
            switch (code) {
            case 0:
                root.lastText = transcriber.text;
                typer.command = [root.script, "type", transcriber.text];
                typer.running = false;
                typer.running = true;
                return;
            case 3: root.fail("whisper.cpp is not installed: sudo pacman -S whisper-cpp"); return;
            case 4: root.fail("No model yet: ~/.config/scripts/dictate.sh setup"); return;
            case 5: root.fail("Nothing was heard"); return;
            default: root.fail("Transcription failed");
            }
        }
    }

    NProcess {
        id: typer
        label: "dictate type"
        quiet: true
        onExited: (code) => {
            root.message = code === 0 ? "" : "Could not type it here: it is on the clipboard";
            root.phase = "done";
            settle.restart();
        }
    }

    function fail(why: string): void {
        root.message = why;
        root.phase = "error";
        settle.restart();
    }

    // done and error stay on screen a moment, then the pill goes.
    Timer {
        id: settle
        interval: root.phase === "error" ? 4500 : 2200
        onTriggered: root.phase = "idle"
    }
}
