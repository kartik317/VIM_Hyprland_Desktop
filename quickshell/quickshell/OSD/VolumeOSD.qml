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

    property int  _lastVol:   -1
    property bool _lastMuted: false
    property bool osdVisible: false
    property int  vol:        0
    property bool muted:      false

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property color danger: "#e06c75"
    readonly property color accent: muted ? danger : Colors.colCyan

    WlrLayershell.layer:         WlrLayer.Overlay
    WlrLayershell.namespace:     "volume-osd"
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
        id: pactlRestartTimer
        interval: 1500
        onTriggered: if (!pactlSub.running) pactlSub.running = true
    }

    Process {
        id: pactlSub
        command: ["pactl", "subscribe"]
        running: true
        onRunningChanged: if (!running) pactlRestartTimer.start()
        stdout: SplitParser {
            onRead: data => {
                if (data.includes("change") && data.includes("sink") && !volQuery.running)
                    volQuery.running = true
            }
        }
    }

    Process {
        id: volQuery
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: SplitParser {
            onRead: data => {
                const m = data.match(/([\d.]+)/)
                if (!m) return
                const newMuted = data.includes("[MUTED]")
                const newVol   = Math.round(parseFloat(m[1]) * 100)
                const changed  = newVol !== root._lastVol || newMuted !== root._lastMuted
                root._lastVol   = newVol
                root._lastMuted = newMuted
                root.vol   = newVol
                root.muted = newMuted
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
                text: root.muted    ? "\uf026"
                    : root.vol > 60 ? "\uf028"
                    : root.vol > 0  ? "\uf027"
                    :                 "\uf026"
                font.family: root.fontFamily
                font.pixelSize: 14
                color: root.accent
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                color: Qt.alpha(Colors.colCyan, 0.15)

                Rectangle {
                    width: parent.width * Math.min(root.vol / 100, 1)
                    height: parent.height
                    color: root.accent
                }
            }

            Text {
                Layout.preferredWidth: 32
                horizontalAlignment: Text.AlignRight
                text: root.muted ? "MUTE" : root.vol
                font.family: root.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: root.muted ? root.danger : Colors.colFg
            }
        }
    }
}
