import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import ".."
import "../components"
import "../services"

// Settings panel: glyph rail on the left, content on the right, all on a
// dot field.
//
// Page navigation is not enough: finding a setting means knowing which page
// it lives on. Search flattens every setting, then the matching row is
// brought into view and circled in red.
PanelWindow {
    id: win
    required property var modelData

    screen: modelData

    readonly property bool onFocusedMonitor:
        (Hyprland.focusedMonitor?.name ?? "") === (win.modelData?.name ?? "")

    property bool open: GlobalState.settingsOpen

    color: "transparent"
    visible: open && onFocusedMonitor
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nothing-settings"
    WlrLayershell.keyboardFocus: win.visible
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore

    // Glyphs are drawn here rather than taken from an icon font: it is the
    // only way to keep the same dot pitch as the rest of the panel. At 5x5
    // the patterns blurred together, hence 7x7.
    readonly property var pages: [
        { key: "look", label: "Appearance", group: "LOOK & FEEL",
          hint: "Theme, size, accent and wallpaper", glyph: [
            "0011100",
            "0111010",
            "1111001",
            "1111001",
            "1111001",
            "0111010",
            "0011100"] },
        { key: "bar", label: "Bar", group: "LOOK & FEEL",
          hint: "The islands along the top and what they show", glyph: [
            "1101011",
            "1101011",
            "0000000",
            "0000000",
            "0000000",
            "0000000",
            "0000000"] },
        { key: "windows", label: "Windows", group: "LOOK & FEEL",
          hint: "Layouts, the control centre and workspaces", glyph: [
            "1110111",
            "1110111",
            "1110111",
            "0000000",
            "1110111",
            "1110111",
            "1110111"] },
        { key: "screen", label: "Screen", group: "LOOK & FEEL",
          hint: "Feedback, night light, power, idle and the lock", glyph: [
            "1111111",
            "1000001",
            "1000001",
            "1000001",
            "1111111",
            "0001000",
            "0011100"] },
        { key: "dock", label: "Dock", group: "LOOK & FEEL",
          hint: "The dock, the edge rail and default apps", glyph: [
            "0000000",
            "0000000",
            "0101010",
            "0101010",
            "0000000",
            "1111111",
            "0000000"] },
        { key: "input", label: "Input", group: "DEVICES",
          hint: "Mouse, touchpad, keyboard and shortcuts", glyph: [
            "0011100",
            "0101010",
            "0101010",
            "0111110",
            "0100010",
            "0100010",
            "0011100"] },
        { key: "sound", label: "Sound", group: "DEVICES",
          hint: "Output, microphone, apps and the equalizer", glyph: [
            "0001000",
            "0011010",
            "1111001",
            "1111001",
            "1111001",
            "0011010",
            "0001000"] },
        { key: "net", label: "Network", group: "DEVICES",
          hint: "Wi-Fi, Bluetooth and your phone", glyph: [
            "1111111",
            "1000001",
            "0111110",
            "0100010",
            "0011100",
            "0000000",
            "0001000"] },
        { key: "essential", label: "Essential", group: "NOTHING",
          hint: "Space, Search, Apps and the Mind", glyph: [
            "0011100",
            "0110110",
            "1100011",
            "1100011",
            "1100011",
            "0110110",
            "0011100"] },
        { key: "game", label: "Game", group: "NOTHING",
          hint: "Game mode, crosshair and overlay widgets", glyph: [
            "0011100",
            "0011100",
            "1111111",
            "1111111",
            "1111111",
            "0011100",
            "0011100"] },
        { key: "hub", label: "Hub", group: "NOTHING",
          hint: "Temperatures, fans and the gaming hub", glyph: [
            "0001000",
            "0101010",
            "0010100",
            "1111111",
            "0010100",
            "0101010",
            "0001000"] },
        { key: "processes", label: "Processes", group: "SYSTEM",
          hint: "What is using the machine right now", glyph: [
            "0000001",
            "0000001",
            "0001001",
            "0001011",
            "0101011",
            "1101111",
            "1111111"] },
        { key: "about", label: "System", group: "SYSTEM",
          hint: "Versions, startup apps, drives and backups", glyph: [
            "0001000",
            "0001000",
            "0000000",
            "0011000",
            "0001000",
            "0001000",
            "0011100"] }
    ]

    readonly property string query: search.text.trim()
    readonly property bool searching: win.query !== ""
    readonly property var results: SettingsIndex.search(win.query)

    // Jump to the setting designated by search and leave it circled for a
    // few seconds, long enough for the eye to find it on the page.
    function reveal(entry: var): void {
        stack.currentIndex = entry.page;
        search.clear();
        GlobalState.settingsFocus = entry.key;
        forget.restart();
    }

    Timer {
        id: forget
        interval: 3200
        onTriggered: GlobalState.settingsFocus = ""
    }

    Timer {
        id: rippleOnOpen
        interval: 120
        onTriggered: {
            trame.ripple(trame.width / 2, trame.height / 2);
            materialize.restart();
        }
    }

    // The ring alone is too close to the field's own resting noise to
    // read as an entrance: a brief brighten-then-settle on every dot
    // is what actually sells "materialising" at this size.
    SequentialAnimation {
        id: materialize
        NumberAnimation { target: trame; property: "baseAlpha"; to: 1; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: trame; property: "baseAlpha"; to: 0.4; duration: Theme.slow; easing.type: Theme.ease }
    }

    function step(d: int): void {
        if (win.searching) {
            const n = win.results.length;
            if (n > 0) results.current = (results.current + d + n) % n;
            return;
        }
        const n = win.pages.length;
        stack.currentIndex = (stack.currentIndex + d + n) % n;
    }
    onQueryChanged: results.current = 0

    // "escape" is refused as a method name: it is a JavaScript global.
    function dismiss(): void {
        if (win.searching) {
            search.clear();
            return;
        }
        GlobalState.settingsOpen = false;
    }

    onOpenChanged: {
        if (win.open) {
            // Qt.callLater alone was not enough: a brand-new layer
            // surface is still going through its Wayland configure/
            // commit round trip at that point, not just a pending
            // QML binding, so the wave needs real wall-clock time.
            rippleOnOpen.restart();
            search.clear();
            if (GlobalState.settingsPage >= 0) {
                stack.currentIndex = GlobalState.settingsPage;
                GlobalState.settingsPage = -1;
                forget.restart();
            } else {
                GlobalState.settingsFocus = "";
                search.takeFocus();
            }
            stack.playEnter();
        }
    }

    readonly property var page: win.pages[stack.currentIndex] ?? win.pages[0]

    Rectangle {
        anchors.fill: parent
        color: Theme.c.scrim
        MouseArea { anchors.fill: parent; onClicked: GlobalState.settingsOpen = false }
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.dismiss()

        NCard {
            id: sheet
            anchors.centerIn: parent
            // The same box as the Nothing Launcher: the two panels this
            // desktop is configured from, equals in size.
            width: Math.min(Theme.px(1240), parent.width - Theme.px(96))
            height: Math.min(Theme.px(860), parent.height - Theme.px(80))
            clip: true
            color: Theme.c.surface

            scale: win.visible ? 1 : 0.97
            Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Theme.ease } }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ── Sidebar ───────────────────────────────────────────
                // Title, search, then the pages in four groups. The dot
                // field lives here only: under the cards it was noise.
                Item {
                    Layout.preferredWidth: Theme.px(276)
                    Layout.maximumWidth: Theme.px(276)
                    Layout.fillHeight: true

                    DotField {
                        id: trame
                        anchors.fill: parent
                        step: Theme.px(15)
                        dotRadius: Theme.px(1)
                        baseAlpha: 0.4
                    }

                    MangaBurst {
                        visible: Theme.manga
                        anchors.fill: parent
                        origin: Qt.point(0, 0)
                        lineColor: Theme.c.onFaint
                        lineCount: 16
                        thickness: 1.4
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Theme.px(18)
                        anchors.bottomMargin: Theme.px(14)
                        spacing: Theme.px(14)

                        ColumnLayout {
                            Layout.leftMargin: Theme.px(6)
                            spacing: Theme.px(2)
                            NLabel { text: "N O T H I N G" }
                            NText {
                                text: "Settings"
                                font.pixelSize: Theme.px(32)
                                font.family: Theme.f.display
                            }
                        }

                        // ── Search ────────────────────────────────────
                        // Up and Down from here: through the results
                        // while searching, through the pages otherwise.
                        // Tab goes on to the page's own controls.
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Theme.px(38)
                            radius: Theme.r.pill
                            color: Theme.c.surface2
                            border.width: 1
                            border.color: (win.searching || search.focused) ? Theme.c.red : Theme.c.outline
                            Behavior on border.color { ColorAnimation { duration: Theme.fast } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Theme.px(14)
                                anchors.rightMargin: Theme.px(8)
                                spacing: Theme.px(8)

                                NIcon {
                                    text: "󰍉"
                                    size: Theme.z.iconM
                                    color: win.searching ? Theme.c.red : Theme.c.onDim
                                }

                                NField {
                                    id: search
                                    Layout.fillWidth: true
                                    implicitWidth: 0
                                    implicitHeight: Theme.px(32)
                                    color: "transparent"
                                    border.width: 0
                                    placeholder: "Search settings"
                                    onStepped: (d) => win.step(d)
                                    onSubmitted: {
                                        if (win.results.length > 0)
                                            win.reveal(win.results[Math.min(results.current, win.results.length - 1)]);
                                    }
                                }

                                CircleButton {
                                    icon: "󰅖"
                                    size: Theme.px(20)
                                    visible: win.searching
                                    onActivated: search.clear()
                                }
                            }
                        }

                        // ── Pages ─────────────────────────────────────
                        Flickable {
                            id: navFlick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: navCol.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true
                            opacity: win.searching ? 0.35 : 1
                            Behavior on opacity { NumberAnimation { duration: Theme.fast } }

                            ColumnLayout {
                                id: navCol
                                width: navFlick.width
                                spacing: Theme.px(2)

                                Repeater {
                                    model: win.pages

                                    ColumnLayout {
                                        id: nav
                                        required property var modelData
                                        required property int index
                                        readonly property bool active: stack.currentIndex === index
                                        readonly property bool opensGroup: index === 0
                                            || win.pages[index - 1].group !== modelData.group

                                        Layout.fillWidth: true
                                        spacing: 0

                                        NLabel {
                                            visible: nav.opensGroup
                                            Layout.topMargin: nav.index === 0 ? Theme.px(2) : Theme.px(14)
                                            Layout.bottomMargin: Theme.px(6)
                                            Layout.leftMargin: Theme.px(12)
                                            text: nav.modelData.group
                                            color: Theme.c.onFaint
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: Theme.px(38)
                                            radius: height / 2
                                            // The lit page is a solid pill in
                                            // the ink colour, as Nothing marks
                                            // a selection: no rule, no outline.
                                            color: nav.active ? Theme.c.on
                                                 : (nma.containsMouse ? Theme.c.surface2 : "transparent")
                                            Behavior on color { ColorAnimation { duration: Theme.fast } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: Theme.px(14)
                                                anchors.rightMargin: Theme.px(14)
                                                spacing: Theme.px(12)

                                                DotMatrix {
                                                    Layout.alignment: Qt.AlignVCenter
                                                    pattern: nav.modelData.glyph
                                                    dot: Theme.px(1.7)
                                                    gap: Theme.px(1.1)
                                                    onColor: nav.active ? Theme.c.red : Theme.c.onDim
                                                    offColor: nav.active ? Theme.c.surface : Theme.c.onFaint
                                                    offOpacity: nav.active ? 0.25 : 0.16
                                                }

                                                NText {
                                                    Layout.fillWidth: true
                                                    text: nav.modelData.label
                                                    color: nav.active ? Theme.c.surface : Theme.c.onDim
                                                    font.weight: nav.active ? Font.Medium : Font.Normal
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: nma
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (m) => {
                                                    const p = nav.mapToItem(trame, m.x, m.y);
                                                    trame.ripple(p.x, p.y);
                                                    if (win.searching) search.clear();
                                                    stack.currentIndex = nav.index;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        NLabel {
                            Layout.fillWidth: true
                            Layout.leftMargin: Theme.px(12)
                            text: "~/.config/nothing"
                            color: Theme.c.onFaint
                            elide: Text.ElideLeft
                        }
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.c.outline }

                // ── Content ───────────────────────────────────────────
                ColumnLayout {
                    Layout.minimumWidth: Theme.px(320)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // The page says what it is, in the display face, with
                    // one line of what lives on it.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Theme.px(36)
                        Layout.rightMargin: Theme.px(20)
                        Layout.topMargin: Theme.px(22)
                        Layout.bottomMargin: Theme.px(10)
                        spacing: Theme.px(16)

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Theme.px(4)

                            NText {
                                text: win.searching ? "Search" : win.page.label
                                font.pixelSize: Theme.px(34)
                                font.family: Theme.f.display
                            }
                            NText {
                                Layout.fillWidth: true
                                text: win.searching
                                    ? (win.results.length === 0 ? "Nothing matches that"
                                       : win.results.length + (win.results.length === 1 ? " setting" : " settings")
                                         + "  ·  ↑↓ to choose, Enter opens")
                                    : win.page.hint
                                color: Theme.c.onDim
                                elide: Text.ElideRight
                            }
                        }

                        CircleButton {
                            Layout.alignment: Qt.AlignTop
                            icon: "󰅖"
                            size: Theme.px(30)
                            onActivated: GlobalState.settingsOpen = false
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        StackLayout {
                            id: stack
                            anchors.fill: parent
                            visible: !win.searching
                            currentIndex: 0

                            function playEnter(): void {
                                const page = stack.children[stack.currentIndex];
                                if (page?.playEnter)
                                    page.playEnter();
                            }

                            SettingsPageLook {}
                            SettingsPageBar {}
                            SettingsPageWindows {}
                            SettingsPageScreen {}
                            SettingsPageDock {}
                            SettingsPageInput {}
                            SettingsPageSound {}
                            SettingsPageNet {}
                            SettingsPageEssential {}
                            SettingsPageGame {}
                            SettingsPageHub {}
                            SettingsPageProcesses {}
                            SettingsPageAbout {}
                        }

                        SettingsResults {
                            id: results
                            anchors.fill: parent
                            visible: win.searching
                            query: win.query
                            results: win.results
                            pages: win.pages
                            onChosen: (entry) => win.reveal(entry)
                        }
                    }
                }
            }
        }
    }
}
