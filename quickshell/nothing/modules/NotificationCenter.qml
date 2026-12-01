import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import ".."
import "../components"
import "../services"

// Notification history, grouped by application.
OverlayWindow {
    id: win
    open: GlobalState.notifCenterOpen
    onCloseRequested: GlobalState.notifCenterOpen = false
    topBias: 0.28
    sheetWidth: Theme.px(460)
    sheetHeight: Math.min(Theme.px(620), screen.height * 0.76)

    onShown: Notifs.markAllSeen()

    MangaBurst {
        visible: Theme.manga
        anchors.fill: parent
        origin: Qt.point(width, 0)
        lineColor: Theme.c.onFaint
        lineCount: 16
        thickness: 1.5
    }

    // Groups opened past their first three, by app name.
    property var expanded: ({})

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ── Header ────────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.px(20)
            Layout.rightMargin: Theme.px(16)
            Layout.topMargin: Theme.px(18)
            Layout.bottomMargin: Theme.px(12)
            spacing: Theme.px(10)

            ColumnLayout {
                spacing: Theme.px(2)
                NText {
                    text: "Notifications"
                    font.pixelSize: Theme.px(26)
                    font.family: Theme.f.display
                }
                NLabel {
                    text: {
                        const n = Notifs.history.length;
                        if (n === 0) return "N O N E";
                        const apps = Notifs.grouped().length;
                        return (n + " KEPT  ·  " + apps + (apps === 1 ? " APP" : " APPS"));
                    }
                }
            }

            Item { Layout.fillWidth: true }

            NPillButton {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: Theme.px(6)
                visible: Notifs.history.length > 0
                text: "Clear all"
                danger: true
                onActivated: Notifs.clearHistory()
            }
        }

        // Do not disturb, as a real switch with its words.
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.px(14)
            Layout.rightMargin: Theme.px(14)
            implicitHeight: Theme.px(46)
            radius: Theme.r.chip
            color: Theme.c.surface2
            border.width: 1
            border.color: Notifs.doNotDisturb ? Theme.c.red : Theme.c.outline
            Behavior on border.color { ColorAnimation { duration: Theme.fast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.px(12)
                anchors.rightMargin: Theme.px(12)
                spacing: Theme.px(10)
                NIcon {
                    Layout.preferredWidth: Theme.px(20)
                    text: Notifs.doNotDisturb ? "󰂛" : "󰂚"
                    size: Theme.z.iconL
                    color: Notifs.doNotDisturb ? Theme.c.red : Theme.c.onDim
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    NText { Layout.fillWidth: true; text: "Do not disturb"; font.weight: Font.Medium }
                    NText {
                        text: Notifs.doNotDisturb ? "Kept here, nothing pops up" : "Off"
                        color: Theme.c.onDim
                        font.pixelSize: Theme.f.small
                    }
                }
                NSwitch {
                    checked: Notifs.doNotDisturb
                    onToggled: (v) => Notifs.doNotDisturb = v
                }
            }
        }

        // ── Groups ────────────────────────────────────────────────────
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: Theme.px(12)
            Layout.leftMargin: Theme.px(14)
            Layout.rightMargin: Theme.px(14)
            Layout.bottomMargin: Theme.px(14)
            clip: true
            spacing: Theme.px(10)
            model: Notifs.grouped()
            boundsBehavior: Flickable.StopAtBounds
            visible: Notifs.history.length > 0

            delegate: Rectangle {
                id: group
                required property var modelData
                readonly property bool open: win.expanded[group.modelData.app] === true
                readonly property var shown: group.open ? group.modelData.items
                                                        : group.modelData.items.slice(0, 3)
                readonly property int hidden: group.modelData.items.length - group.shown.length

                width: ListView.view.width
                implicitHeight: col.implicitHeight + Theme.px(16)
                radius: Theme.r.card
                color: Theme.c.surface2
                border.width: Theme.manga ? Theme.px(2) : 1
                border.color: Theme.c.outline

                HoverHandler { id: groupHover }

                ColumnLayout {
                    id: col
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.px(8)
                    spacing: 0

                    // App: its icon, its name, how many, and a way to
                    // clear just this app.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Theme.px(6)
                        Layout.rightMargin: Theme.px(4)
                        Layout.topMargin: Theme.px(4)
                        Layout.bottomMargin: Theme.px(4)
                        spacing: Theme.px(9)

                        AppIcon {
                            size: Theme.px(18)
                            appId: group.modelData.items[0]?.desktopEntry ?? ""
                            iconName: group.modelData.items[0]?.appIcon ?? ""
                        }
                        NLabel {
                            Layout.fillWidth: true
                            text: group.modelData.app
                            dim: false
                            elide: Text.ElideRight
                        }
                        Rectangle {
                            implicitWidth: countLabel.implicitWidth + Theme.px(14)
                            implicitHeight: Theme.px(20)
                            radius: height / 2
                            color: Theme.c.surface3
                            NLabel { id: countLabel; anchors.centerIn: parent; text: group.modelData.items.length; color: Theme.c.red }
                        }
                        CircleButton {
                            icon: "󰩹"
                            size: Theme.px(22)
                            opacity: groupHover.hovered ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                            onActivated: {
                                for (const n of group.modelData.items.slice())
                                    Notifs.forget(n.key);
                            }
                        }
                    }

                    Repeater {
                        model: group.shown

                        Item {
                            id: item
                            required property var modelData
                            required property int index
                            property bool leaving: false

                            Layout.fillWidth: true
                            implicitHeight: leaving ? 0 : row.implicitHeight + Theme.px(20)
                            clip: true
                            opacity: leaving ? 0 : 1
                            Behavior on implicitHeight { NumberAnimation { duration: 180; easing.type: Easing.InQuad } }
                            Behavior on opacity { NumberAnimation { duration: 140 } }

                            // Plays out, then goes: the list closes over it
                            // instead of jumping.
                            function dismiss(): void {
                                item.leaving = true;
                                gone.start();
                            }
                            Timer { id: gone; interval: 190; onTriggered: Notifs.forget(item.modelData.key) }

                            HoverHandler { id: itemHover }

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.r.chip
                                color: Theme.c.surface3
                                opacity: itemHover.hovered && Notifs.canOpen(item.modelData) ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                            }

                            // Hairline above all but the first.
                            Rectangle {
                                visible: item.index > 0
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: Theme.px(10)
                                anchors.rightMargin: Theme.px(10)
                                height: 1
                                color: Theme.c.outline
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: Notifs.canOpen(item.modelData)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notifs.activate(item.modelData)
                            }

                            RowLayout {
                                id: row
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.leftMargin: Theme.px(10)
                                anchors.rightMargin: Theme.px(6)
                                anchors.topMargin: Theme.px(10)
                                spacing: Theme.px(8)

                                // Critical gets the red dot.
                                Rectangle {
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: Theme.px(6)
                                    implicitWidth: Theme.px(5); implicitHeight: implicitWidth
                                    radius: implicitWidth / 2
                                    color: item.modelData.urgency === NotificationUrgency.Critical
                                        ? Theme.c.red : Theme.c.onFaint
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Theme.px(2)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Theme.px(8)
                                        NText {
                                            Layout.fillWidth: true
                                            text: item.modelData.summary
                                            font.pixelSize: Theme.f.body
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                        }
                                        NLabel {
                                            text: Notifs.relative(item.modelData.time)
                                            color: Theme.c.onFaint
                                        }
                                    }

                                    NText {
                                        Layout.fillWidth: true
                                        text: item.modelData.body
                                        visible: text !== ""
                                        color: Theme.c.onDim
                                        font.pixelSize: Theme.f.small
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }

                                    NotifActions {
                                        Layout.topMargin: Theme.px(4)
                                        entry: item.modelData
                                    }
                                }

                                CircleButton {
                                    Layout.alignment: Qt.AlignTop
                                    icon: "󰅖"
                                    size: Theme.px(20)
                                    opacity: itemHover.hovered ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                                    onActivated: item.dismiss()
                                }
                            }
                        }
                    }

                    // More than three: the rest folded behind one line.
                    NPillButton {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: Theme.px(6)
                        Layout.bottomMargin: Theme.px(2)
                        visible: group.hidden > 0 || group.open && group.modelData.items.length > 3
                        text: group.open ? "Show less" : group.hidden + " more"
                        onActivated: {
                            const next = Object.assign({}, win.expanded);
                            next[group.modelData.app] = !group.open;
                            win.expanded = next;
                        }
                    }
                }
            }
        }

        // ── Nothing here ──────────────────────────────────────────────
        // Anchored to the centre of a full-size area rather than aligned
        // inside a ColumnLayout, which sized itself to its widest child
        // and sat left of the sheet's middle.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: Notifs.history.length === 0

            Column {
                anchors.centerIn: parent
                spacing: Theme.px(10)

                DotMatrix {
                    anchors.horizontalCenter: parent.horizontalCenter
                    pattern: ["0001000", "0011100", "0111110", "0111110",
                              "0111110", "1111111", "0000000", "0001000"]
                    dot: Theme.px(5)
                    gap: Theme.px(3)
                    onColor: Theme.c.onDim
                    offColor: Theme.c.onFaint
                    offOpacity: 0.25
                }
                NText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "All quiet"
                    font.pixelSize: Theme.px(20)
                    font.family: Theme.f.display
                }
                NLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "N E W   O N E S   L A N D   H E R E"
                    color: Theme.c.onFaint
                }
            }
        }
    }
}
