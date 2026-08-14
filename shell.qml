import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ShellRoot {
    id: root

    PanelWindow {
        id: scannerWindow
        visible: true
        width: 900
        height: 640

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        // Anchor to top-left with draggable margins instead of leaving the
        // window unanchored (which is why it was stuck dead-center with no
        // way to move it — layer-shell surfaces have no WM decorations at all).
        anchors { top: true; left: true }

        // Start roughly centered on a typical screen; the drag handle below
        // then adjusts these margins directly.
        property real posX: (Screen.width  - width)  / 2
        property real posY: (Screen.height - height) / 2
        margins.left: posX
        margins.top:  posY

        ScannerPanel {
            id: scannerPanel
            anchors.fill: parent
            isWindowVisible: scannerWindow.visible

            // The panel can't safely assign isWindowVisible itself (it's one-way
            // bound from the window), so it asks via signals instead.
            onRequestHide: scannerWindow.visible = false
            onRequestShow: {
                scannerWindow.visible = true
                scannerWindow.raise()
            }

            // Drag-to-move: TitleBar exposes a dragged(dx, dy) signal (add this
            // to TitleBar.qml if it isn't there yet — see note below) that fires
            // as the user drags the title bar.
            onTitleBarDragged: function(dx, dy) {
                scannerWindow.posX = Math.max(0, Math.min(Screen.width  - scannerWindow.width,  scannerWindow.posX + dx))
                scannerWindow.posY = Math.max(0, Math.min(Screen.height - scannerWindow.height, scannerWindow.posY + dy))
            }
        }
    }

    // Lets an external keybind (e.g. niri) reopen/raise the window after it's
    // been backgrounded — matches the "mod+Return to open" hint in the banner.
    // Wire a niri keybind to: `qs ipc call scanner toggle` (adjust to your
    // actual quickshell invocation/config name).
    IpcHandler {
        target: "scanner"

        function toggle(): void {
            scannerWindow.visible = !scannerWindow.visible
            if (scannerWindow.visible) scannerWindow.raise()
        }

        function show(): void {
            scannerWindow.visible = true
            scannerWindow.raise()
        }

        function hide(): void {
            scannerWindow.visible = false
        }
    }
}
