import QtQuick
import QtQuick.Layouts
import ".."
import "../components"
import "../components/reveal.js" as Reveal

// Search results, all settings together.
//
// Takes the place of the current page while typing: showing both would
// overlay a list on a page that no longer has anything to do with the
// query.
Flickable {
    id: root

    property string query: ""
    property var results: []
    property var pages: []
    // The one Enter opens, moved with Up and Down from the search field.
    property int current: 0
    signal chosen(var entry)

    contentWidth: width
    contentHeight: col.implicitHeight + Theme.px(54)
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    // Same reading column as a page, and the hits in one card, so search
    // looks like a page of its own rather than a list dropped on top.
    // The count lives in the panel header.
    ColumnLayout {
        id: col
        width: Math.min(root.width - Theme.px(36) - Theme.px(28), Theme.px(820))
        x: Theme.px(36)
        y: Theme.px(14)
        spacing: 0

        NText {
            Layout.fillWidth: true
            Layout.topMargin: Theme.px(10)
            visible: root.results.length === 0
            text: "Nothing matches \u201c" + root.query + "\u201d. Try a shorter word."
            color: Theme.c.onDim
            font.pixelSize: Theme.f.body
        }

        Rectangle {
            Layout.fillWidth: true
            visible: root.results.length > 0
            implicitHeight: hits.implicitHeight + Theme.px(16)
            radius: Theme.r.card
            color: Theme.c.surface2
            border.width: Theme.manga ? Theme.px(2) : 1
            border.color: Theme.c.outline

            ColumnLayout {
                id: hits
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.px(8)
                spacing: Theme.px(2)

                Repeater {
                    model: root.results

                    Rectangle {
                        id: hit
                        required property var modelData
                        required property int index

                        readonly property string pageLabel:
                            root.pages[hit.modelData.page]?.label ?? ""

                        Layout.fillWidth: true
                        implicitHeight: Theme.px(48)
                        radius: Theme.r.chip
                        // The hit Enter opens: marked as such.
                        readonly property bool lead: hit.index === root.current
                        onLeadChanged: if (lead) Reveal.into(hit)
                        readonly property color wash: Theme.c.surface3
                        color: Qt.rgba(wash.r, wash.g, wash.b,
                                       (hma.containsMouse || hit.lead) ? 1 : 0)
                        Behavior on color { ColorAnimation { duration: Theme.fast } }

                        opacity: 0
                        NumberAnimation {
                            id: appear
                            target: hit; property: "opacity"
                            from: 0; to: 1
                            duration: Theme.fast; easing.type: Easing.OutQuad
                        }
                        Timer {
                            running: true
                            interval: Math.min(hit.index, 12) * 26
                            onTriggered: appear.start()
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.px(8)
                            anchors.rightMargin: Theme.px(12)
                            spacing: Theme.px(14)

                            Rectangle {
                                implicitWidth: Theme.px(32)
                                implicitHeight: Theme.px(32)
                                radius: Theme.px(10)
                                color: hit.lead ? Theme.c.red : Theme.c.surface3
                                NIcon {
                                    anchors.centerIn: parent
                                    text: hit.modelData.icon ?? "󰒓"
                                    size: Theme.z.iconL
                                    color: hit.lead ? Theme.c.onAccent : Theme.c.onDim
                                }
                            }

                            NText {
                                Layout.fillWidth: true
                                text: hit.modelData.label
                                font.pixelSize: Theme.px(14)
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitWidth: pl.implicitWidth + Theme.px(18)
                                implicitHeight: Theme.px(24)
                                radius: height / 2
                                color: "transparent"
                                border.width: 1
                                border.color: Theme.c.outline
                                NLabel { id: pl; anchors.centerIn: parent; text: hit.pageLabel }
                            }

                            NIcon {
                                text: hit.lead ? "󰌑" : "󰅂"
                                size: Theme.z.iconM
                                color: hit.lead ? Theme.c.red : Theme.c.onFaint
                            }
                        }

                        MouseArea {
                            id: hma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.chosen(hit.modelData)
                        }
                    }
                }
            }
        }
    }
}
