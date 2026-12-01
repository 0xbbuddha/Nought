import QtQuick
import QtQuick.Layouts
import ".."
import "../components"
import "../services"

// Sound: what plays where, what listens, and how loud each app is.
// The control centre's audio panel holds the same things in a hurry;
// this is the page with room for the microphone and every device.
// All of it is Pipewire through Quickshell, live: nothing is written to
// a file, and Pipewire (WirePlumber) remembers the defaults itself -
// except the Equalizer section at the bottom, which is the one thing
// here that has to be (see services/Eq.qml for why).
SettingsPage {
    id: page

    SettingsSection {
        title: "Output"

        SettingRow {
            key: "soundOutput"
            label: "Volume"
            hint: Audio.sink ? Audio.nameOf(Audio.sink) : "No output device"
        }

        LevelRow {
            Layout.fillWidth: true
            visible: Audio.audio !== null
            icon: Audio.muted ? "󰝟" : "󰕾"
            value: Audio.volume
            accent: Audio.muted ? Theme.c.onFaint : Theme.c.on
            onIconClicked: if (Audio.audio) Audio.audio.muted = !Audio.audio.muted
            onMoved: (v) => { if (Audio.audio) Audio.audio.volume = v; }
        }

        SettingRow {
            key: "soundDevice"
            label: "Output device"
            hint: "Click one to make it the default; apps follow"
        }

        SinkList {
            Layout.fillWidth: true
        }

        // Only when there is an actual choice, as in the audio panel.
        SettingRow {
            key: "soundProfile"
            visible: AudioProfiles.profiles.length > 1
            label: "Card profile"
            hint: "Which connector the sound card drives: jack, HDMI…"
        }

        DotPicker {
            visible: AudioProfiles.profiles.length > 1
            options: AudioProfiles.profiles.map(p =>
                ({ label: p.label, value: p.card + "\n" + p.id }))
            current: {
                const a = AudioProfiles.profiles.find(p => p.active);
                return a ? (a.card + "\n" + a.id) : "";
            }
            onPicked: (v) => {
                const parts = v.split("\n");
                AudioProfiles.setProfile(parts[0], parts[1]);
            }
        }
    }

    SettingsSection {
        title: "Microphone"

        SettingRow {
            key: "soundMic"
            label: "Input level"
            hint: Audio.hasMic
                ? Audio.nameOf(Audio.source) + (Audio.micMuted ? " · muted" : "")
                : "No microphone"
        }

        LevelRow {
            Layout.fillWidth: true
            visible: Audio.hasMic
            icon: Audio.micMuted ? "󰍭" : "󰍬"
            value: Audio.mic?.volume ?? 0
            accent: Audio.micMuted ? Theme.c.onFaint : Theme.c.red
            onIconClicked: Audio.toggleMic()
            onMoved: (v) => { if (Audio.mic) Audio.mic.volume = v; }
        }

        SettingRow {
            key: "soundInputDevice"
            label: "Input device"
            visible: Audio.sources.length > 0
            hint: "Mute from anywhere: SUPER+ALT+M"
        }

        SinkList {
            Layout.fillWidth: true
            inputs: true
        }
    }

    SettingsSection {
        title: "Applications"

        SettingRow {
            key: "soundApps"
            label: "Per-app volume"
            hint: Audio.streams.length === 0 ? "Nothing is playing right now"
                : (Audio.sinks.length > 1 ? "Click an app's output to send it elsewhere; it is remembered" : "")
        }

        AppMixer {
            Layout.fillWidth: true
            routes: true
        }
    }

    SettingsSection {
        title: "Equalizer"

        SettingRow {
            key: "eqEnabled"
            label: "Enable"
            hint: "Adds a \"Nought EQ\" output - pick it from Output device above to actually hear it"
            DotSwitch {
                checked: Config.eqEnabled
                onToggled: (v) => { Config.eqEnabled = v; Config.save(); }
            }
        }

        EqBoard {
            Layout.fillWidth: true
            Layout.topMargin: Theme.px(4)
        }

        SettingRow {
            key: "eqApply"
            label: "Apply"
            hint: Eq.applying ? "Working…"
                : (Eq.fault !== "" ? Eq.fault
                   : (Eq.dirty ? "What you hear is not this yet. Restarts the audio for a moment"
                      : "Up to date. Applying restarts PipeWire, every output mutes for a moment"))
            // Red while what is on the board is not what is playing.
            Rectangle {
                implicitWidth: applyLabel.implicitWidth + Theme.px(26)
                implicitHeight: Theme.px(30)
                radius: height / 2
                color: Eq.dirty && !Eq.applying ? Theme.c.red : (applyMa.containsMouse ? Theme.c.on : Theme.c.surface3)
                opacity: Eq.applying ? 0.5 : 1
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                NText {
                    id: applyLabel
                    anchors.centerIn: parent
                    text: Eq.applying ? "Applying…" : "Apply"
                    color: Eq.dirty && !Eq.applying ? Theme.c.onAccent
                         : (applyMa.containsMouse ? Theme.c.surface : Theme.c.on)
                }
                MouseArea {
                    id: applyMa
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !Eq.applying
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Eq.apply()
                }
            }
        }
    }
}
