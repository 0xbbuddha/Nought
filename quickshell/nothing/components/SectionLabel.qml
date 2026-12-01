import QtQuick
import ".."

// A section's title, as Settings draws one: a red dot, then the name
// tracked out in capitals.
Row {
    property string text: ""
    spacing: Theme.px(8)

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.px(5); height: width; radius: width / 2
        color: Theme.c.red
    }
    NLabel {
        anchors.verticalCenter: parent.verticalCenter
        text: parent.text.toUpperCase().split("").join(" ")
        font.pixelSize: Theme.f.tiny
        font.letterSpacing: 0
    }
}
