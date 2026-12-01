import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

// The equalizer as a board of dots, the way the Glyph would draw one.
//
// Ten columns of 25 dots, one per band, either side of a 0 dB line: a
// boost lights upward from the line, a cut downward, the head a red
// knob. The smooth response the ten bands make is drawn in red over
// them, and, while something plays, the music's own spectrum stands
// faintly behind, so a boost can be seen landing on the sound.
//
// Drag along a column to set it (whole dB), scroll for a step, double
// click for 0. Tab reaches the board; Left/Right pick a band, Up/Down
// move it.
Item {
    id: root

    // Twin of scripts/eq-file.py's BANDS.
    readonly property var freqs: [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    readonly property var bands: {
        const b = Config.eqBands ?? [];
        return b.length === 10 ? b : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    }
    readonly property int range: 12        // dB either way
    readonly property int rows: 25         // one dot per dB

    function label(hz: int): string { return hz >= 1000 ? (hz / 1000) + "k" : String(hz); }
    function gainText(g: int): string { return (g > 0 ? "+" : "") + g + " dB"; }

    function setBand(i: int, g: int): void {
        const v = Math.max(-root.range, Math.min(root.range, Math.round(g)));
        if (root.bands[i] === v) return;
        const next = root.bands.slice();
        next[i] = v;
        Config.eqBands = next;
        Config.save();
    }
    function setAll(list: var): void {
        Config.eqBands = list.slice();
        Config.save();
    }

    // The band being worked on (drag, hover or keyboard), -1 for none.
    property int active: -1
    property bool dragging: false

    implicitHeight: col.implicitHeight

    // Spectrum only while this is on screen and music plays.
    readonly property bool wantsCava: Player.playing && root.visible
    onWantsCavaChanged: root.wantsCava ? Cava.addListener() : Cava.removeListener()
    Component.onCompleted: if (root.wantsCava) Cava.addListener()
    Component.onDestruction: if (root.wantsCava) Cava.removeListener()

    activeFocusOnTab: true
    onActiveFocusChanged: {
        if (activeFocus && root.active < 0) root.active = 0;
        else if (!activeFocus && !root.dragging) root.active = -1;
    }
    Keys.onLeftPressed: root.active = Math.max(0, root.active - 1)
    Keys.onRightPressed: root.active = Math.min(9, root.active + 1)
    Keys.onUpPressed: root.setBand(root.active, root.bands[root.active] + 1)
    Keys.onDownPressed: root.setBand(root.active, root.bands[root.active] - 1)

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Theme.px(12)

        // ── Readout: the band in hand, or the shape as a whole ─────────
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.px(12)

            DisplayText {
                text: root.active >= 0 ? root.label(root.freqs[root.active]) + " Hz" : "EQ"
                size: Theme.px(26)
            }
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                visible: root.active >= 0
                implicitWidth: gainLabel.implicitWidth + Theme.px(16)
                implicitHeight: Theme.px(24)
                radius: height / 2
                color: root.active >= 0 && root.bands[root.active] !== 0 ? Theme.c.red : Theme.c.surface3
                NLabel {
                    id: gainLabel
                    anchors.centerIn: parent
                    text: root.active >= 0 ? root.gainText(root.bands[root.active]) : ""
                    color: root.active >= 0 && root.bands[root.active] !== 0 ? Theme.c.onAccent : Theme.c.on
                }
            }
            Item { Layout.fillWidth: true }
            NLabel {
                text: !Config.eqEnabled ? "O F F" : (Player.playing ? "L I V E" : "")
                color: Config.eqEnabled ? Theme.c.red : Theme.c.onFaint
            }
        }

        // ── The board ─────────────────────────────────────────────────
        Rectangle {
            id: board
            Layout.fillWidth: true
            implicitHeight: Theme.px(250)
            radius: Theme.r.chip
            color: Theme.c.surface
            border.width: 1
            border.color: root.activeFocus ? Theme.c.red : Theme.c.outline
            clip: true
            // Off, it is still editable, just set back.
            opacity: Config.eqEnabled ? 1 : 0.55
            Behavior on opacity { NumberAnimation { duration: Theme.med } }

            readonly property real padX: Theme.px(18)
            readonly property real padY: Theme.px(16)
            readonly property real colW: (width - padX * 2) / 10
            readonly property real pitch: (height - padY * 2) / (root.rows - 1)
            readonly property real zeroY: padY + pitch * root.range
            function cx(i: int): real { return board.padX + board.colW * (i + 0.5); }
            function gy(g: real): real { return board.zeroY - g * board.pitch; }

            // The music, faint, behind everything: Cava's 25 bars spread
            // across the width, rising from the 0 dB line.
            Repeater {
                model: Cava.bars
                Rectangle {
                    required property int index
                    readonly property real v: root.wantsCava ? (Cava.values[index] ?? 0) : 0
                    readonly property real slot: (board.width - board.padX * 2) / Cava.bars
                    x: board.padX + index * slot + slot * 0.2
                    width: slot * 0.6
                    height: v * (board.zeroY - board.padY)
                    y: board.zeroY - height
                    radius: Theme.px(2)
                    color: Theme.c.onFaint
                    opacity: 0.35
                }
            }

            // 0 dB.
            Rectangle {
                x: board.padX; width: board.width - board.padX * 2
                y: board.zeroY; height: 1
                color: Theme.c.outline
            }

            // The columns.
            Repeater {
                model: 10
                Item {
                    id: band
                    required property int index
                    readonly property int g: root.bands[band.index]
                    readonly property bool hot: root.active === band.index
                    x: board.cx(band.index) - width / 2
                    width: board.colW
                    height: board.height

                    // Hover wash on the column in hand.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: board.padY - Theme.px(8)
                        width: Math.min(parent.width - Theme.px(6), Theme.px(34))
                        height: board.height - board.padY * 2 + Theme.px(16)
                        radius: width / 2
                        color: Theme.c.surface3
                        opacity: band.hot ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    }

                    Repeater {
                        model: root.rows
                        Rectangle {
                            required property int index
                            // Top row is +12, bottom -12.
                            readonly property int db: root.range - index
                            readonly property bool lit: band.g > 0 ? (db > 0 && db <= band.g)
                                                     : band.g < 0 ? (db < 0 && db >= band.g) : false
                            readonly property bool zero: db === 0
                            width: zero ? Theme.px(5) : Theme.px(4)
                            height: width
                            radius: width / 2
                            x: band.width / 2 - width / 2
                            y: board.padY + index * board.pitch - height / 2
                            color: lit ? Theme.c.on : (zero ? Theme.c.onDim : Theme.c.onFaint)
                            opacity: lit || zero ? 1 : (band.hot ? 0.7 : 0.35)
                            Behavior on color { ColorAnimation { duration: 80 } }
                        }
                    }

                    // The knob, on the band's own level.
                    Rectangle {
                        width: band.hot ? Theme.px(14) : Theme.px(10)
                        height: width
                        radius: width / 2
                        x: band.width / 2 - width / 2
                        y: board.gy(band.g) - height / 2
                        color: band.g === 0 ? Theme.c.surface : Theme.c.red
                        border.width: Theme.px(2)
                        border.color: band.g === 0 ? Theme.c.onDim : Theme.c.red
                        Behavior on y { NumberAnimation { duration: 90 } }
                        Behavior on width { NumberAnimation { duration: Theme.fast } }
                    }
                }
            }

            // The response, smoothed through the ten bands (Catmull-Rom),
            // with a light wash down to the 0 dB line. Repainted only when
            // a band or the size changes.
            Canvas {
                id: curve
                anchors.fill: parent
                property var pts: root.bands
                property color ink: Theme.c.red
                onPtsChanged: requestPaint()
                onInkChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d");
                    g.reset();
                    const p = [];
                    for (let i = 0; i < 10; i++) p.push([board.cx(i), board.gy(curve.pts[i])]);
                    const all = [[board.padX, p[0][1]]].concat(p, [[board.width - board.padX, p[9][1]]]);
                    const path = () => {
                        g.moveTo(all[0][0], all[0][1]);
                        for (let i = 0; i < all.length - 1; i++) {
                            const p0 = all[Math.max(0, i - 1)], p1 = all[i], p2 = all[i + 1],
                                  p3 = all[Math.min(all.length - 1, i + 2)];
                            g.bezierCurveTo(p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6,
                                            p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6,
                                            p2[0], p2[1]);
                        }
                    };
                    g.beginPath(); path();
                    g.lineTo(board.width - board.padX, board.zeroY);
                    g.lineTo(board.padX, board.zeroY);
                    g.closePath();
                    g.globalAlpha = 0.12; g.fillStyle = curve.ink; g.fill();
                    g.globalAlpha = 1;
                    g.beginPath(); path();
                    g.lineWidth = Theme.px(2); g.strokeStyle = curve.ink; g.stroke();
                }
            }

            // Input: one area for the whole board, the column under the
            // pointer is the band.
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true   // the page scrolls; this drags
                cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                function bandAt(x: real): int {
                    return Math.max(0, Math.min(9, Math.floor((x - board.padX) / board.colW)));
                }
                function gainAt(y: real): int { return Math.round((board.zeroY - y) / board.pitch); }
                onPositionChanged: (m) => {
                    if (root.dragging) root.setBand(root.active, gainAt(m.y));
                    else root.active = bandAt(m.x);
                }
                onExited: if (!root.dragging && !root.activeFocus) root.active = -1
                onPressed: (m) => {
                    root.active = bandAt(m.x);
                    root.dragging = true;
                    root.setBand(root.active, gainAt(m.y));
                }
                onReleased: root.dragging = false
                onDoubleClicked: (m) => root.setBand(bandAt(m.x), 0)
                onWheel: (w) => {
                    const i = bandAt(w.x);
                    root.active = i;
                    root.setBand(i, root.bands[i] + (w.angleDelta.y > 0 ? 1 : -1));
                }
            }
        }

        // Frequencies under their columns.
        Item {
            Layout.fillWidth: true
            implicitHeight: Theme.px(14)
            Repeater {
                model: 10
                NLabel {
                    required property int index
                    x: board.cx(index) - width / 2
                    text: root.label(root.freqs[index])
                    color: root.active === index ? Theme.c.red : Theme.c.onDim
                }
            }
        }

        // ── Shapes to start from ──────────────────────────────────────
        DotPicker {
            Layout.leftMargin: 0
            options: [
                { label: "Flat",     value: "0,0,0,0,0,0,0,0,0,0" },
                { label: "Bass",     value: "6,5,4,2,0,0,0,0,0,0" },
                { label: "Vocal",    value: "-2,-2,-1,1,3,4,3,1,0,-1" },
                { label: "Treble",   value: "0,0,0,0,0,1,2,4,5,6" },
                { label: "Loudness", value: "5,4,2,0,-1,-1,0,2,4,5" }
            ]
            current: root.bands.join(",")
            onPicked: (v) => root.setAll(String(v).split(",").map(Number))
        }
    }
}
