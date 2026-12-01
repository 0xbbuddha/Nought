import QtQuick
import ".."

// Recent load as thin vertical bars, oldest on the left.
//
// This replaces a row of dots that showed only the present value. A dot
// gauge answers "how loaded is it right now", which the figure beside it
// already answers; the bars answer "and was it just now", which nothing
// else here did. Thin repeated marks stay in the Nothing language either
// way, so the change costs no identity.
//
// Drawn on a Canvas rather than as a Repeater of Rectangles: forty items
// rebuilt every two seconds, in five rows, is a lot of scene graph for
// forty little sticks.
Item {
    id: root

    property var values: []
    property color barColor: Theme.c.on
    property color idleColor: Theme.c.onFaint
    // Above this, the bar turns red. The row is meant to be glanced at,
    // so trouble has to read without the figure being consulted.
    property real hotAt: 0.85
    property color hotColor: Theme.c.red

    // A floor so a near-idle metric still draws a baseline rather than
    // disappearing, which reads as "no data" instead of "nothing to do".
    property real minBar: Theme.px(1)
    // How many columns the grid always has.
    property int span: 30

    implicitHeight: Theme.px(12)

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            // Always the full grid, newest on the right: with only a few
            // samples yet, the left of it is ghost dots, not blank.
            const all = root.values ?? [];
            const vals = all.slice(-root.span);
            const n = Math.max(root.span, vals.length);
            const pad = n - vals.length;
            const w = width;
            const h = height;
            if (w <= 0 || h <= 0)
                return;

            // Each sample a column of dots lit from the bottom, the rest a
            // faint ghost grid: the dot language instead of hairline bars,
            // which at this height merged into a single line.
            const slot = w / n;
            const rows = Math.max(3, Math.floor(h / Theme.px(3)));
            const r = Math.max(0.6, Math.min(slot, h / rows) * 0.34);
            for (let i = 0; i < n; i++) {
                const v = i < pad ? 0 : Math.max(0, Math.min(1, vals[i - pad]));
                const lit = v <= 0.02 ? 0 : Math.max(1, Math.round(v * rows));
                const cx = i * slot + slot / 2;
                for (let k = 0; k < rows; k++) {
                    const on = k < lit;
                    ctx.globalAlpha = on ? 1 : 0.35;
                    ctx.fillStyle = !on ? root.idleColor
                                  : (v >= root.hotAt ? root.hotColor : root.barColor);
                    ctx.beginPath();
                    ctx.arc(cx, h - (k + 0.5) * (h / rows), r, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    onValuesChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    onBarColorChanged: canvas.requestPaint()
    onIdleColorChanged: canvas.requestPaint()
    Component.onCompleted: canvas.requestPaint()
}
