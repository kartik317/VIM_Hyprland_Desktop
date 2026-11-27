import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import "../theme"

MouseArea {
    id: root
    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor

    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12

    property bool compact: false        // true = icon only (used by the vim bar)
    property bool wheelEnabled: true    // bar sets this to (mode === "INSERT")

    // ── output (sink) ──
    property var sink: Pipewire.defaultAudioSink
    readonly property bool ready: sink && sink.ready
    readonly property bool muted: ready && sink.audio.muted
    readonly property int vol: ready ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool hovered: root.containsMouse

    // ── input (source) ──
    property var source: Pipewire.defaultAudioSource
    readonly property bool micReady: source && source.ready
    readonly property bool micMuted: micReady && source.audio.muted
    readonly property int micVol: micReady ? Math.round(source.audio.volume * 100) : 0

    function nodeName(n) {
        if (!n) return "none"
        return n.nickname || n.description || n.name
    }

    readonly property string sinkName: nodeName(sink)
    readonly property string sourceName: nodeName(source)

    readonly property string outText: !ready ? "--" : muted ? "MUTE" : vol + "%"
    readonly property string micText: !micReady ? "--" : micMuted ? "MUTE" : micVol + "%"

    readonly property string volBar: {
        let n = Math.max(0, Math.min(10, Math.round(vol / 10)))
        return "█".repeat(n) + "░".repeat(10 - n)
    }

    readonly property string icon: {
        if (!ready) return String.fromCodePoint(0xF0581)
        if (muted) return "\udb81\udd81"
        if (vol === 0) return String.fromCodePoint(0xF0581)
        if (vol < 34) return String.fromCodePoint(0xF057F)
        if (vol < 67) return String.fromCodePoint(0xF0580)
        return String.fromCodePoint(0xF057E)
    }

    // Lock width across all possible volume glyphs without binding loops or Item-delegate errors
    Item {
        id: iconMetrics
        visible: false

        readonly property var candidates: [
            String.fromCodePoint(0xF0581),
            "\udb81\udd81",
            String.fromCodePoint(0xF057F),
            String.fromCodePoint(0xF0580),
            String.fromCodePoint(0xF057E)
        ]

        readonly property real maxWidth: {
            var m = 0;
            for (var i = 0; i < metricRepeater.count; i++) {
                var item = metricRepeater.itemAt(i);
                if (item && item.advanceWidth > m) {
                    m = item.advanceWidth;
                }
            }
            return Math.ceil(m);
        }

        Repeater {
            id: metricRepeater
            model: iconMetrics.candidates
            delegate: Item {
                required property string modelData
                readonly property real advanceWidth: glyphMetrics.advanceWidth

                TextMetrics {
                    id: glyphMetrics
                    font.family: root.fontFamily
                    font.pixelSize: root.fontSize
                    text: modelData
                }
            }
        }
    }

    // Reserve width for the non-compact label so it doesn't resize between states
    TextMetrics {
        id: widest
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        font.bold: true
        text: " 100%"
    }

    onWheel: function(wheel) {
        if (!root.wheelEnabled || !root.ready) return;
        let step = 0.01;
        let currentVol = root.sink.audio.volume;
        if (wheel.angleDelta.y > 0) {
            root.sink.audio.volume = Math.min(1.0, currentVol + step);
        } else if (wheel.angleDelta.y < 0) {
            root.sink.audio.volume = Math.max(0.0, currentVol - step);
        }
    }

    onClicked: function(mouse) {
        if (mouse.button === Qt.RightButton) {
            wiremixProcess.running = true;
        } else if (mouse.button === Qt.LeftButton) {
            if (root.ready) {
                root.sink.audio.muted = !root.sink.audio.muted;
            }
        }
    }

    Process {
        id: wiremixProcess
        command: ["kitty", "-e", "wiremix"]
    }

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    RowLayout {
        id: layout
        anchors.fill: parent
        spacing: 6

        Text {
            id: iconText
            Layout.preferredWidth: iconMetrics.maxWidth
            horizontalAlignment: Text.AlignHCenter
            text: root.icon
            color: root.muted ? Colors.colBrightBlack : root.hovered ? Colors.colCyan : Colors.colFg
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
        }

        Text {
            id: label
            visible: !root.compact
            Layout.preferredWidth: Math.ceil(widest.advanceWidth)
            text: {
                if (!root.ready) return "_"
                if (root.muted) return " MUTE"
                return " " + root.vol + "%"
            }
            color: root.muted ? Colors.colBrightBlack : root.hovered ? Colors.colCyan : Colors.colFg
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            font.bold: true
        }
    }
}
