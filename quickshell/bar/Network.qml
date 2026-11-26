import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import Quickshell.Io
import "../theme"

MouseArea {
    id: root
    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: function(event) { nmProcess.running = true; }

    property string fontFamily: "JetBrainsMono Nerd Font"

    property bool compact: false   // true = icon only (used by the bar)
    property bool polling: false   // true = sample link speed + throughput every second

    // ── new speed data (read these from the popup) ──
    property string linkSpeed: "--"   // negotiated wifi rate, e.g. "866 Mbit/s"
    property string rxRate: "--"      // live download, e.g. "1.2 MB/s"
    property string txRate: "--"      // live upload

    Process {
        id: nmProcess
        command: ["kitty", "-e", "nmtui"]
    }

    property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    property var active: wifiDevice ? wifiDevice.networks.values.find(n => n.connected) : null

    readonly property string ifname: wifiDevice ? wifiDevice.name : ""
    readonly property real signal: active ? active.signalStrength : 0
    readonly property int signalPercent: Math.round(signal * 100)
    readonly property int maxNameLength: 12
    readonly property bool hovered: root.containsMouse

    // untruncated name for the popup
    readonly property string fullName: {
        if (!Networking.wifiEnabled) return "wifi off"
        if (!active) return "no_link :("
        return active.name
    }

    readonly property string displayName: {
        if (!active) return ""
        let name = active.name
        return name.length > maxNameLength
            ? name.substring(0, maxNameLength) + "…"
            : name
    }

    readonly property string icon: {
        if (!Networking.wifiEnabled) return String.fromCodePoint(0xF05AA)
        if (!active) return String.fromCodePoint(0xF092D)

        let tier = signal >= 0.75 ? 4
            : signal >= 0.5 ? 3
            : signal >= 0.25 ? 2
            : 1

        return String.fromCodePoint(0xF091F + (tier - 1) * 3)
    }

    readonly property color tone: !Networking.wifiEnabled ? Colors.colBrightBlack
                                : !active ? "#e06c75"
                                : hovered ? Colors.colCyan
                                : Colors.colFg

    // ── speed sampling ──
    // iw gives the negotiated link rate (falls back to nmcli's AP rate if iw is missing),
    // /proc/net/dev gives byte counters for the live throughput.
    readonly property string statsScript:
        `iw dev "$1" link 2>/dev/null | grep -i bitrate || nmcli -t -f IN-USE,RATE dev wifi list ifname "$1" 2>/dev/null | grep '^\\*'; echo ---; grep -E "^ *$1:" /proc/net/dev`

    property double _lastRx: 0
    property double _lastTx: 0
    property double _lastT: 0

    function fmtRate(bps) {
        if (bps >= 1048576) return (bps / 1048576).toFixed(1) + " MB/s"
        if (bps >= 1024) return Math.round(bps / 1024) + " KB/s"
        return Math.round(bps) + " B/s"
    }

    function parseStats(out) {
        const parts = out.split("---")
        const link = parts[0] || ""
        const stats = (parts[1] || "").trim()

        let m = link.match(/tx bitrate:\s*([\d.]+)\s*MBit\/s/i)
        if (!m) m = link.match(/^\*:\s*([\d.]+)\s*Mbit\/s/im)
        root.linkSpeed = m ? Math.round(parseFloat(m[1])) + " Mbit/s" : "--"

        const f = stats.substring(stats.indexOf(":") + 1).trim().split(/\s+/)
        if (f.length < 9) return

        const rx = parseFloat(f[0])
        const tx = parseFloat(f[8])
        const now = Date.now()

        if (root._lastT > 0 && now > root._lastT) {
            const dt = (now - root._lastT) / 1000
            root.rxRate = root.fmtRate(Math.max(0, (rx - root._lastRx) / dt))
            root.txRate = root.fmtRate(Math.max(0, (tx - root._lastTx) / dt))
        }
        root._lastRx = rx
        root._lastTx = tx
        root._lastT = now
    }

    onPollingChanged: {
        if (!polling) {
            _lastT = 0
            rxRate = "--"
            txRate = "--"
        }
    }

    Process {
        id: speedProc
        command: ["sh", "-c", root.statsScript, "sh", root.ifname]
        stdout: StdioCollector {
            onStreamFinished: root.parseStats(text)
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.polling && root.ifname !== ""
        triggeredOnStart: true
        onTriggered: {
            if (!speedProc.running) speedProc.running = true
        }
    }

    RowLayout {
        id: layout
        anchors.fill: parent
        spacing: 6

        Text {
            text: root.icon
            color: root.tone
            font.family: root.fontFamily
            font.pixelSize: 14
        }

        Text {
            visible: !root.compact
            text: {
                if (!Networking.wifiEnabled) return "off"
                if (!root.active) return "no_link"
                return root.displayName
            }
            color: root.tone
            font.family: root.fontFamily
            font.pixelSize: 13
            font.bold: true
        }
    }
}

