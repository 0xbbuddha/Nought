pragma Singleton

import QtQuick
import Quickshell

// Shortcut catalogue, shown by the cheatsheet (SUPER + /).
// Do not name this singleton "Keys": it would shadow the attached
// Keys.onEscapePressed property in every file that imports it.
// Kept by hand rather than read from "hyprctl binds", which only
// returns "__lua 444" as the action and would be unreadable.
//
// An item's `id`, where one is set, is the same id services/Keybinds.qml
// rebinds under - these keys are only the default, and Cheatsheet.qml is
// what actually shows what is bound right now.
Singleton {
    readonly property var groups: [
        {
            title: "Panels",
            icon: "󰕰",
            items: [
                { keys: ["SUPER"],          label: "Essential Search" },
                { id: "launcher",        keys: ["SUPER", "R"],     label: "Essential Search" },
                { keys: ["SUPER", "Tab"],   label: "Essential Search" },
                { id: "clipboard",       keys: ["SUPER", "V"],     label: "Clipboard" },
                { id: "bar",             keys: ["SUPER", "N"],     label: "Control centre" },
                { id: "notifications",   keys: ["SUPER", "B"],     label: "Notifications" },
                { id: "game",            keys: ["SUPER", "G"],     label: "Game bar" },
                { id: "settings",        keys: ["SUPER", "I"],     label: "Settings" },
                { id: "essential",       keys: ["SUPER", "A"],     label: "Essential Space" },
                { id: "apps",            keys: ["SUPER", "ALT", "A"], label: "Essential Apps" },
                { id: "nothinglauncher", keys: ["SUPER", "ALT", "L"], label: "Nothing Launcher" },
                { id: "glyphnext",       keys: ["SUPER", "SHIFT", "G"], label: "Next Glyph surface" },
                { id: "displays",        keys: ["SUPER", "P"],     label: "Displays, brightness, night light" },
                { id: "nightlight",      keys: ["SUPER", "ALT", "B"], label: "Night light on or off" },
                { id: "caffeine",        keys: ["SUPER", "ALT", "I"], label: "Keep the screen awake" },
                { id: "processes",       keys: ["CTRL", "SHIFT", "Esc"], label: "Processes" },
                { id: "wallpaperpicker", keys: ["SUPER", "SHIFT", "T"], label: "Wallpaper picker" },
                { id: "wallpapernext",   keys: ["SUPER", "ALT", "W"], label: "Next wallpaper" },
                { id: "cheatsheet",      keys: ["SUPER", "/"],     label: "This cheatsheet" },
                { id: "session",         keys: ["CTRL", "ALT", "Del"], label: "Session menu" },
                { id: "dictate",         keys: ["SUPER", "ALT", "D"], label: "Dictation, typed where you are" }
            ]
        },
        {
            title: "Search (SUPER)",
            icon: "󰍉",
            items: [
                { keys: [">"], label: "Applications only" },
                { keys: [";"], label: "Clipboard" },
                { keys: [":"], label: "Emoji" },
                { keys: ["="], label: "Calculator (qalc)" },
                { keys: ["$"], label: "Run a command" },
                { keys: ["?"], label: "Search the web" },
                { keys: ["/"], label: "Shell actions" },
                { keys: ["CTRL", "Enter"], label: "Ask Gemini" }
            ]
        },
        {
            title: "Applications",
            icon: "󰀻",
            items: [
                { keys: ["SUPER", "Enter"], label: "Terminal" },
                { keys: ["SUPER", "T"],      label: "Terminal" },
                { keys: ["SUPER", "E"],      label: "Files" },
                { keys: ["SUPER", "W"],      label: "Browser" },
                { keys: ["SUPER", "C"],      label: "Code editor" },
                { keys: ["SUPER", "X"],      label: "Text editor" },
                { keys: ["CTRL", "SUPER", "V"], label: "Audio mixer" }
            ]
        },
        {
            title: "Windows",
            icon: "󰖯",
            items: [
                { keys: ["SUPER", "Q"],      label: "Close" },
                { keys: ["SUPER", "SHIFT", "F"], label: "Maximise" },
                { keys: ["SUPER", "D"],      label: "Vesktop" },
                { keys: ["SUPER", "F"],      label: "Fullscreen" },
                { keys: ["SUPER", "SHIFT", "ALT", "P"], label: "Pin" },
                { keys: ["SUPER", "J"],      label: "Toggle split, or promote in scrolling" },
                { keys: ["SUPER", ","],      label: "Narrower" },
                { keys: ["SUPER", ";"],      label: "Wider" },
                { keys: ["SUPER", "ALT", "Space"], label: "Floating" },
                { keys: ["SUPER", "arrows"], label: "Move focus" },
                { keys: ["SUPER", "SHIFT", "arrows"], label: "Move the window" },
                { keys: ["SUPER", "click"],   label: "Move with the mouse" },
                { keys: ["SUPER", "right click"], label: "Resize" }
            ]
        },
        {
            title: "Scrolling layout",
            icon: "󰜨",
            items: [
                { keys: ["SUPER", "ALT", "arrows"], label: "Move along the tape" },
                { keys: ["SUPER", "SHIFT", "ALT", "arrows"], label: "Carry the column with you" },
                { keys: ["SUPER", "ALT", "Up"],     label: "Window into its own column" },
                { keys: ["SUPER", "ALT", "Down"],   label: "Window into the column before it" },
                { keys: ["SUPER", "ALT", "C"],      label: "Centre the column" },
                { keys: ["SUPER", "ALT", "Return"], label: "Column to the full screen" },
                { keys: ["SUPER", "ALT", "⌫"], label: "Column back to its usual width" }
            ]
        },
        {
            title: "Workspaces",
            icon: "󰧨",
            items: [
                { keys: ["SUPER"],               label: "See all 10 workspaces" },
                { keys: ["SUPER", "1..0"],       label: "Go to workspace" },
                { keys: ["SUPER", "ALT", "1..0"], label: "Send the window there" },
                { keys: ["SUPER", "scroll"],     label: "Next or previous workspace" },
                { keys: ["CTRL", "SUPER", "←→"], label: "Relative workspace" },
                { keys: ["SUPER", "S"],          label: "Scratchpad" },
                { keys: ["SUPER", "ALT", "S"],   label: "Send the window there" }
            ]
        },
        {
            title: "Capture",
            icon: "󰄀",
            items: [
                { keys: ["SUPER", "SHIFT", "S"],  label: "Capture: click, highlight or drag" },
                { keys: ["CTRL", "SHIFT", "S"],   label: "Capture a selection" },
                { keys: ["Print"],              label: "Capture the screen" },
                { keys: ["CTRL", "Print"],      label: "Capture to a file" },
                { keys: ["SUPER", "SHIFT", "X"],  label: "OCR a selection" },
                { keys: ["SUPER", "SHIFT", "C"],  label: "Colour picker" },
                { keys: ["key"],                label: "Essential Key · capture" },
                { keys: ["key", "×2"],          label: "Essential Key · open" },
                { keys: ["hold key"],           label: "Essential Key · voice note" },
                { keys: ["SUPER", "SHIFT", "R"],  label: "Record a region" },
                { keys: ["CTRL", "ALT", "R"],   label: "Record the screen" },
                { keys: ["SUPER", "SHIFT", "ALT", "R"], label: "Record with audio" }
            ]
        },
        {
            title: "Game",
            icon: "󰊴",
            items: [
                { keys: ["SUPER", "G"],        label: "Game bar" },
                { keys: ["SUPER", "ALT", "G"], label: "Toggle game mode" },
                { keys: ["SUPER", "ALT", "X"], label: "Toggle crosshair" }
            ]
        },
        {
            title: "System",
            icon: "󰒓",
            items: [
                { keys: ["SUPER", "L"],       label: "Lock" },
                { keys: ["SUPER", "SHIFT", "L"], label: "Suspend" },
                { keys: ["SUPER", "Esc"],   label: "Session menu" },
                { keys: ["SUPER", "-", "="],  label: "Screen zoom" },
                { keys: ["SUPER", "SHIFT", "P"], label: "Play or pause" },
                { keys: ["SUPER", "SHIFT", "N"], label: "Next track" },
                { keys: ["SUPER", "SHIFT", "B"], label: "Previous track" },
                { keys: ["SUPER", "SHIFT", "M"], label: "Mute" }
            ]
        }
    ]

    function search(query: string): var {
        const q = query.trim().toLowerCase();
        if (q === "") return groups;
        return groups
            .map(g => ({
                title: g.title,
                icon: g.icon,
                items: g.items.filter(i =>
                    i.label.toLowerCase().includes(q)
                    || i.keys.join(" ").toLowerCase().includes(q))
            }))
            .filter(g => g.items.length > 0);
    }
}
