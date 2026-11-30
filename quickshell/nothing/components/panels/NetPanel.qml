import QtQuick
import QtQuick.Layouts
import "../.."
import ".."
import "../../services"

// Wi-Fi or Bluetooth, depending on `kind`: a header, then the galaxy.
// Hosted by the flyout and, inline, by the control centre.
//
// `active` is what drives scanning, so it has to be told whether the
// panel is really on screen: an inline copy inside a closed control
// centre must not hold the Bluetooth radio.
ColumnLayout {
    id: root

    property string kind: "wifi"
    property bool active: false

    function syncScan(): void {
        Net.scanWifi(root.active && root.kind === "wifi");
        Net.scanBt(root.active && root.kind === "bt" && Net.btConnected.length === 0);
    }

    onActiveChanged: root.syncScan()
    onKindChanged: if (root.active) root.syncScan()

    // Discovery is renewed only while nothing is connected or mid
    // handshake. An active scan steals the radio from A2DP, and blindly
    // restarting it every 25 seconds knocked a freshly connected speaker
    // straight back off. It also stands down the moment a device starts
    // connecting, which is why the guard is a binding and not just a
    // check inside onTriggered.
    readonly property bool mayScan: root.active && root.kind === "bt"
        && Net.btPowered && !Net.btWorking && Net.btConnected.length === 0

    onMayScanChanged: if (root.kind === "bt" && !mayScan) Net.scanBt(false)

    Timer {
        interval: 30000
        repeat: true
        running: root.mayScan
        onTriggered: if (!Net.btScanning) Net.scanBt(true)
    }

    spacing: Theme.px(8)

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.px(8)

        NIcon {
            text: root.kind === "bt" ? "󰂯" : Net.glyph
            size: Theme.z.iconM
            dy: 1
        }

        NText {
            Layout.fillWidth: true
            text: root.kind === "bt" ? "Bluetooth" : "Wi-Fi"
            font.pixelSize: Theme.f.big
            font.weight: Font.Medium
        }

        NSwitch {
            checked: root.kind === "bt" ? Net.btPowered : Net.wifiEnabled
            onToggled: (v) => {
                if (root.kind === "bt") Net.toggleBt();
                else Net.toggleWifi();
            }
        }
    }

    // Says what the panel is doing. The scan already ran on open,
    // but nothing showed it, so the list read as frozen and the
    // only recourse was closing and reopening.
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.px(8)

        NLabel {
            Layout.fillWidth: true
            text: {
                if (root.kind !== "bt")
                    return Net.name;
                if (Net.btWorking)
                    return "CONNECTING";
                if (Net.btScanning)
                    return "SCANNING";
                return Net.btLabel;
            }
            elide: Text.ElideRight
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: Theme.px(5)
            height: width
            radius: width / 2
            color: Theme.c.red
            visible: root.kind === "bt" && (Net.btScanning || Net.btWorking)

            SequentialAnimation on opacity {
                running: parent.visible
                loops: Animation.Infinite
                NumberAnimation { to: 0.2; duration: 640 }
                NumberAnimation { to: 1; duration: 640 }
            }
        }

        CircleButton {
            icon: "󰑐"
            size: Theme.px(20)
            visible: root.kind === "bt" && Net.btPowered
            enabled: !Net.btScanning && !Net.btWorking
            opacity: enabled ? 1 : 0.3
            onActivated: Net.scanBt(true)
        }
    }

    // Says why nothing happened, which the panel never did.
    NText {
        Layout.fillWidth: true
        visible: root.kind === "bt" && Net.btMessage !== ""
        text: Net.btMessage
        color: Theme.c.red
        wrapMode: Text.WordWrap
    }

    // What the radio reaches, as a galaxy around a core. Clicking a
    // body joins it; the core powers on, says the state, asks for a
    // password, and disconnects when held. See NetGalaxy.qml.
    NetGalaxy {
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        kind: root.kind
        active: root.active
    }

    NLabel {
        Layout.alignment: Qt.AlignHCenter
        visible: root.kind === "bt" ? Net.btPowered : Net.wifiEnabled
        color: Theme.c.onFaint
        text: "CLICK TO JOIN  ·  RIGHT-CLICK TO FORGET  ·  HOLD THE CORE TO DROP"
    }

    // The way out when the built-in agent is not enough: a device
    // that wants a passkey typed needs a real manager.
    NPillButton {
        Layout.alignment: Qt.AlignLeft
        visible: root.kind === "bt" && Net.btPowered && Net.btWizard
        text: "PAIR A NEW DEVICE"
        onActivated: {
            Net.openBtWizard();
            GlobalState.netPanel = "";
        }
    }

    // A refused connection used to leave the row exactly as it was,
    // which is indistinguishable from nothing having happened.
    NText {
        Layout.fillWidth: true
        visible: root.kind === "wifi" && Net.wifiMessage !== ""
        text: Net.wifiMessage
        color: Theme.c.red
        wrapMode: Text.WordWrap
    }
}
