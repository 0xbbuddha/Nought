// The logic added with the lock widgets, the bar editor and the network
// galaxy: pulled out of the QML like the other tests here and run in Node.
//   node newlogic_test.js Config.qml BarPreview.qml NetGalaxy.qml
const fs = require("fs"), assert = require("assert");
const [cfgSrc, barSrc, galSrc] = process.argv.slice(2).map(f => fs.readFileSync(f, "utf8"));

// Every 4-space-indented function of a file, multi-line or one-line.
function fnsOf(src) {
    const out = {};
    const multi = /^    function (\w+)\(([^)]*)\)(?::\s*\w+)?\s*\{\n([\s\S]*?)\n    \}$/gm;
    const single = /^    function (\w+)\(([^)]*)\)(?::\s*\w+)?\s*\{ (.*) \}$/gm;
    for (const re of [multi, single]) {
        let m;
        while ((m = re.exec(src)))
            out[m[1]] = { p: m[2].split(",").map(x => x.split(":")[0].trim()).filter(Boolean), b: m[3] };
    }
    return out;
}
// Binds a file's functions onto `root`, with `env` as their free names.
function bind(src, root, env, only) {
    const fns = fnsOf(src);
    const names = Object.keys(env);
    for (const [n, f] of Object.entries(fns)) {
        if (only && !only.includes(n)) continue;
        root[n] = new Function(...names, `return function(${f.p}){${f.b}}`)(...names.map(k => env[k]));
    }
    return root;
}

// ── Config: one set of widget operations, two lists ───────────────────
const registry = { group: id => ({ clock: "Time", clockDial: "Clock", clockLight: "Time", weather: "Weather", media: "Media" })[id] ?? "" };
function config(widgets, lockWidgets) {
    const a = { widgets, lockWidgets, barLeft: [], barCentre: [], barRight: [] };
    const root = { saves: 0, save() { this.saves++; } };
    bind(cfgSrc, root, { a, root, WidgetRegistry: registry },
         ["hasWidget", "addWidget", "removeWidget", "toggleWidget", "chooseWidget", "moveWidget",
          "_list", "barZone", "setBarZone", "barPlace", "barMove", "barZoneOf"]);
    return { a, root };
}

let c = config(["clock", "weather"], ["media"]);
assert.ok(c.root.hasWidget("clock"), "no key means the desktop list");
assert.ok(!c.root.hasWidget("media"));
assert.ok(c.root.hasWidget("media", "lockWidgets"));

c.root.chooseWidget("weather", "lockWidgets");
assert.deepStrictEqual(c.a.lockWidgets, ["media", "weather"], "choosing on the lock list appends there");
assert.deepStrictEqual(c.a.widgets, ["clock", "weather"], "and leaves the desktop alone");

c.root.chooseWidget("clockLight", "lockWidgets");
c.root.chooseWidget("clockLight", "widgets");
assert.deepStrictEqual(c.a.widgets, ["clockLight", "weather"], "a face of the same family swaps in, in place");
assert.deepStrictEqual(c.a.lockWidgets, ["media", "weather", "clockLight"]);

c.root.chooseWidget("weather", "lockWidgets");
assert.deepStrictEqual(c.a.lockWidgets, ["media", "clockLight"], "choosing what is there takes it out");

c.root.moveWidget(0, 1, "lockWidgets");
assert.deepStrictEqual(c.a.lockWidgets, ["clockLight", "media"]);
c.root.moveWidget(1, 1, "lockWidgets");
assert.deepStrictEqual(c.a.lockWidgets, ["clockLight", "media"], "moving past the end does nothing");

c = config(undefined, undefined);
c.root.addWidget("clock", "lockWidgets");
assert.deepStrictEqual(c.a.lockWidgets, ["clock"], "a list never written yet starts empty");

// ── Bar editor: where a drop lands ───────────────────────────────────
function editor(left, centre, right) {
    const cfg = config([], []);
    cfg.a.barLeft = left; cfg.a.barCentre = centre; cfg.a.barRight = right;
    const ed = { dragId: "", dragFrom: "", dragX: 0, dragY: 0, pressX: 0, pressY: 0, hoverZone: "", dropAt: 0 };
    Object.defineProperty(ed, "dragging", { get() { return this.dragId !== ""; } });
    const BarRegistry = { meta: id => ({ window: { zone: "left" }, cpu: { zone: "right" } })[id] ?? null };
    bind(barSrc, ed, { root: ed, Config: cfg.root, BarRegistry, Theme: { px: v => v } },
         ["beginDrag", "moveDrag", "endDrag"]);
    ed.indexForDrop = () => ed.dropAt;   // positions are the view's business
    return { ed, cfg };
}
function drag(e, id, from, to, at, travel = 40) {
    e.ed.beginDrag(id, from, 0, 0);
    e.ed.moveDrag(travel, 0);
    e.ed.hoverZone = to;
    e.ed.dropAt = at;
    e.ed.endDrag();
}

let e = editor(["workspaces", "media"], ["apps", "clock", "essential"], ["net"]);
drag(e, "workspaces", "left", "centre", 0);
assert.deepStrictEqual(e.cfg.a.barCentre, ["workspaces", "apps", "clock", "essential"], "into another zone, at the spot shown");
assert.deepStrictEqual(e.cfg.a.barLeft, ["media"]);

drag(e, "workspaces", "centre", "centre", 3);   // past essential's slot, the dragged one still counted
assert.deepStrictEqual(e.cfg.a.barCentre, ["apps", "clock", "workspaces", "essential"], "along its own zone, minus its own slot");

drag(e, "net", "right", "centre", 4);
assert.deepStrictEqual(e.cfg.a.barCentre, ["apps", "clock", "workspaces", "essential", "net"], "at the very end");

drag(e, "net", "centre", "", 0);
assert.strictEqual(e.cfg.root.barZoneOf("net"), "", "let go outside every zone: out of the bar");

drag(e, "clock", "centre", "centre", 0, 2);
assert.strictEqual(e.cfg.root.barZoneOf("clock"), "", "a click on a placed chip takes it out");

drag(e, "window", "", "", 0, 2);
assert.strictEqual(e.cfg.root.barZoneOf("window"), "left", "a click in Available adds to its usual zone");
drag(e, "nameless", "", "", 0, 2);
assert.strictEqual(e.cfg.root.barZoneOf("nameless"), "right", "with no usual zone, the right one");
assert.strictEqual(e.ed.dragId, "", "every gesture ends the drag");

// ── Network galaxy ───────────────────────────────────────────────────
const g = { bodies: [] };
bind(galSrc, g, { root: g, Theme: { px: v => v } }, ["ringOf", "countIn", "battDots", "level"]);
g.ringStart = [0, 3, 8]; g.ringCap = [3, 5, 7];
assert.deepStrictEqual([0, 2, 3, 7, 8, 14].map(g.ringOf), [0, 0, 1, 1, 2, 2], "3 inner, 5 middle, the rest outer");
g.bodies = new Array(5);
assert.deepStrictEqual([0, 1, 2].map(g.countIn), [3, 2, 1], "a ring never counts zero: no division by it");
assert.deepStrictEqual([0, 0.05, 0.2, 0.21, 0.5, 1, 1.4].map(g.battDots), [1, 1, 1, 2, 3, 5, 5], "battery as five dots, never none");
assert.strictEqual(g.level(0), 0);
assert.ok(g.level(1e9) === 1, "throughput is capped");
assert.ok(g.level(1024) < g.level(1024 * 1024), "and grows with it");

console.log("newlogic: lock widgets, bar editor drops, galaxy rings ok");
