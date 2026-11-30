import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import "../components"
import "../components/widgets"
import "../services"

// The shell's own lock screen, on ext-session-lock.
//
// One surface per monitor, all reading the same Lock singleton, so the
// attempt and the failure are the same everywhere. The compositor keeps
// these surfaces on screen even if the shell dies, which is what makes
// this safe to run: a crash leaves you locked out of the desktop, never
// let in.
Scope {
    id: root

    function checkLock(): void {
        Lock.secure = session.secure;
        if (Lock.locked && !session.locked)
            Lock.compositorReleased();
    }

    PersistentProperties {
        id: persisted
        reloadableId: "lockState"
        property bool locked: false
        onReloaded: {
            Lock.locked = persisted.locked;
            Qt.callLater(root.checkLock);
        }
    }

    Connections {
        target: Lock
        function onLockedChanged(): void {
            persisted.locked = Lock.locked;
            Qt.callLater(root.checkLock);
        }
    }

    WlSessionLock {
        id: session
        locked: Lock.locked

        onSecureStateChanged: {
            Lock.secure = session.secure;
            if (!session.secure && Lock.locked)
                Qt.callLater(Lock.compositorReleased);
        }

        surface: WlSessionLockSurface {
            id: pane
            color: Theme.c.surface

            LockFace {
                anchors.fill: parent
                screen: pane.screen
                leaving: root.leaving
            }
        }
    }

    // Only once PAM said yes.
    Connections {
        target: Lock
        function onGranted(action: string): void {
            // PAM has said yes; the faces play their way out first, and
            // only then does the lock let go.
            leave.action = action;
            root.leaving = true;
            leave.restart();
        }
    }

    property bool leaving: false

    Timer {
        id: leave
        property string action: ""
        interval: 420
        onTriggered: {
            Lock.locked = false;
            Lock.reset();
            root.leaving = false;
            if (leave.action !== "") {
                Lock.pendingAction = leave.action;
                GlobalState.sessionOpen = true;
            }
        }
    }
}
