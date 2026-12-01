import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../components"
import "../services"

// Pick the region then the action. This panel closes before grim;
// the launcher and game bar stay up so they can be in the shot.
OverlayWindow {
    id: win
    open: GlobalState.screenshotOpen
    onCloseRequested: GlobalState.screenshotOpen = false
    sheetWidth: Theme.px(470)
    sheetHeight: Theme.px(300)

    property string mode: "region"

    function go(action: string): void {
        GlobalState.screenshotOpen = false;
        delay.action = action;
        delay.restart();
    }

    // Let the layer vanish before capturing.
    Timer {
        id: delay
        property string action: "save"
        interval: 220
        onTriggered: Shot.capture(win.mode, action)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.px(20)
        spacing: Theme.px(16)

        // ── Header ────────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(10)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.px(2)
                NText {
                    text: "Screenshot"
                    font.pixelSize: Theme.px(26)
                    font.family: Theme.f.display
                }
                NLabel { text: "W H A T ,   T H E N   W H A T   T O   D O   W I T H   I T" }
            }
            CircleButton {
                Layout.alignment: Qt.AlignTop
                icon: "󰅖"
                size: Theme.px(28)
                onActivated: GlobalState.screenshotOpen = false
            }
        }

        // ── What: pills, the chosen one solid ─────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(8)

            Repeater {
                model: [
                    { key: "region", label: "Selection", icon: "󰆞" },
                    { key: "window", label: "Window",    icon: "󰖯" },
                    { key: "screen", label: "Screen",    icon: "󰍹" }
                ]

                Rectangle {
                    id: modeBtn
                    required property var modelData
                    readonly property bool active: win.mode === modelData.key

                    Layout.fillWidth: true
                    implicitHeight: Theme.px(40)
                    radius: height / 2
                    color: active ? Theme.c.on : (mma.containsMouse ? Theme.c.surface3 : "transparent")
                    border.width: active ? 0 : 1
                    border.color: Theme.c.outline
                    Behavior on color { ColorAnimation { duration: Theme.fast } }

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.px(8)
                        NIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modeBtn.modelData.icon
                            size: Theme.z.iconM
                            color: modeBtn.active ? Theme.c.red : Theme.c.onDim
                        }
                        NText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modeBtn.modelData.label
                            color: modeBtn.active ? Theme.c.surface : Theme.c.onDim
                            font.weight: modeBtn.active ? Font.Medium : Font.Normal
                        }
                    }

                    MouseArea {
                        id: mma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.mode = modeBtn.modelData.key
                    }
                }
            }
        }

        // ── Then: round buttons, red under the pointer ────────────────
        // A Row with fifths by hand: in a RowLayout the columns kept
        // their own width and bunched up on the left.
        Row {
            id: acts
            Layout.fillWidth: true
            Layout.topMargin: Theme.px(4)

            Repeater {
                model: [
                    { key: "copy", label: "Copy",      icon: "󰅍" },
                    { key: "save", label: "Keep",      icon: "󰆓" },
                    { key: "edit", label: "Annotate",  icon: "󰏫" },
                    { key: "ocr",  label: "Text",      icon: "󰈚" },
                    { key: "translate", label: "Translate", icon: "󰗊" }
                ]

                ColumnLayout {
                    id: actBtn
                    required property var modelData
                    width: acts.width / 5
                    spacing: Theme.px(8)

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: Theme.px(54)
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: ama.containsMouse ? Theme.c.red : Theme.c.surface2
                        border.width: ama.containsMouse ? 0 : 1
                        border.color: Theme.c.outline
                        scale: ama.pressed ? 0.93 : (ama.containsMouse ? 1.06 : 1)
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Theme.ease } }

                        NIcon {
                            anchors.centerIn: parent
                            text: actBtn.modelData.icon
                            size: Theme.z.iconL
                            color: ama.containsMouse ? Theme.c.onAccent : Theme.c.on
                        }

                        MouseArea {
                            id: ama
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.go(actBtn.modelData.key)
                        }
                    }

                    NLabel {
                        Layout.alignment: Qt.AlignHCenter
                        text: actBtn.modelData.label
                        color: ama.containsMouse ? Theme.c.red : Theme.c.onDim
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Where it goes, and the one thing worth knowing about OCR.
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(8)
            Rectangle {
                implicitWidth: Theme.px(5); implicitHeight: implicitWidth
                radius: implicitWidth / 2
                color: Theme.c.red
            }
            NLabel {
                Layout.fillWidth: true
                text: "Saved to ~/Pictures/Captures  ·  OCR in English "
                    + "(pacman -S tesseract-data-fra for French)"
                color: Theme.c.onFaint
                elide: Text.ElideRight
            }
        }
    }

}
