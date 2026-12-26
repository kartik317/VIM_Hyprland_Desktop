import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../theme"

// Standalone tray popup, bottom middle of the focused monitor
// qs ipc call tray toggle
Scope {
    id: root

    property bool open: false

    IpcHandler {
        target: "tray"
        function toggle(): void {
            if (!root.open) {
                var mon = Hyprland.focusedMonitor
                var scr = Quickshell.screens.find(function(s) { return mon && s.name === mon.name })
                if (scr) win.screen = scr
            }
            root.open = !root.open
        }
    }

    PanelWindow {
        id: win
        visible: root.open

        WlrLayershell.namespace: "qstray"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // only anchored to the bottom, so it is centred horizontally
        anchors.bottom: true
        margins.bottom: 4       // sits just above the bar

        implicitWidth: strip.implicitWidth + 12
        implicitHeight: 30
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Colors.colBg
            border.width: 1
            border.color: Colors.colCyan

            TrayStrip {
                id: strip
                anchors.centerIn: parent
                height: 22
                maxWidth: win.screen ? win.screen.width * 0.5 : 600
                open: root.open
                fontFamily: "JetBrainsMono Nerd Font"
                fontSize: 12
                onCloseRequested: root.open = false
            }
        }
    }
}
