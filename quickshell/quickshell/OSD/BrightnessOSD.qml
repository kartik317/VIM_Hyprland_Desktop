import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"

PanelWindow {
    id: root
    property var modelData
    screen: modelData

    property int  _lastBrightness: -1
    property bool osdVisible:      false
    property int  brightness:      0

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property color accent: Colors.colCyan

    WlrLayershell.layer:         WlrLayer.Overlay
    WlrLayershell.namespace:     "brightness-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: 0

    anchors.bottom: true
    margins.bottom: 4
    implicitWidth:  200
    implicitHeight: 32
    color: "transparent"

    mask: Region { item: root.osdVisible ? card : null }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.osdVisible = false
    }

    Timer {
        id: watchRestartTimer
        interval: 1500
        onTriggered: if (!brightnessWatch.running) brightnessWatch.running = true
    }

    Process {
        id: brightnessWatch
        command: ["sh", "-c",
            "inotifywait -q -m -e modify --format '%f' " +
            "/sys/class/backlight/$(ls /sys/class/backlight | head -n1)/brightness"
        ]
        running: true
        onRunningChanged: if (!running) watchRestartTimer.start()
        stdout: SplitParser {
            onRead: data => {
                if (!brightnessQuery.running)
                    brightnessQuery.running = true
            }
        }
    }

    Process {
        id: brightnessQuery
        command: ["brightnessctl", "info"]
        stdout: SplitParser {
            onRead: data => {
                const m = data.match(/Current brightness:\s*\d+\s*\((\d+)%\)/)
                if (!m) return
                const newBrightness = parseInt(m[1])
                const changed = newBrightness !== root._lastBrightness
                root._lastBrightness = newBrightness
                root.brightness = newBrightness
                if (changed) {
                    root.osdVisible = true
                    hideTimer.restart()
                }
            }
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        visible: root.osdVisible
        radius: 0
        color: Settings.transparency ? Qt.alpha(Colors.colBg, 0.65) : Colors.colBg
        border.color: Qt.alpha(Colors.colCyan, 0.35)
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            Text {
                Layout.preferredWidth: 16
                horizontalAlignment: Text.AlignHCenter
                text: root.brightness > 60 ? "\udb80\udcda"
                    : root.brightness > 20 ? "\udb80\udcdb"
                    :                         "\udb80\udcdc"
                font.family: root.fontFamily
                font.pixelSize: 14
                color: root.accent
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                color: Qt.alpha(Colors.colCyan, 0.15)

                Rectangle {
                    width: parent.width * Math.min(root.brightness / 100, 1)
                    height: parent.height
                    color: root.accent
                }
            }

            Text {
                Layout.preferredWidth: 32
                horizontalAlignment: Text.AlignRight
                text: root.brightness
                font.family: root.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: Colors.colFg
            }
        }
    }
}
