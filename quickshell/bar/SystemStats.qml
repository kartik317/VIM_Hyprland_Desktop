import Quickshell
import Quickshell.Io
import QtQuick
import "../theme"

// Icon-only system stats item for the bar. Samples CPU %, CPU temperature and RAM once a second,
// but only while `polling` is true (bind it to the popup's visibility).
MouseArea {
    id: root
    implicitWidth: iconText.implicitWidth
    implicitHeight: iconText.implicitHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property string fontFamily: "JetBrainsMono Nerd Font"
    property bool polling: false

    readonly property bool hovered: root.containsMouse
    readonly property string icon: "\udb80\ude9a"

    // ── data for the popup ──
    property int cpuPercent: -1        // -1 until the second sample arrives
    property real tempMilli: -1        // millidegrees C, -1 = no sensor found
    property real ramTotalKb: 0
    property real ramAvailKb: 0

    readonly property real ramUsedKb: Math.max(0, ramTotalKb - ramAvailKb)
    readonly property int ramPercent: ramTotalKb > 0 ? Math.round(100 * ramUsedKb / ramTotalKb) : 0
    readonly property int tempC: tempMilli >= 0 ? Math.round(tempMilli / 1000) : -1

    readonly property string cpuText: cpuPercent >= 0 ? cpuPercent + "%" : "--"
    readonly property string tempText: tempC >= 0 ? tempC + "\u00b0C" : "n/a"
    readonly property string ramText: ramTotalKb > 0
        ? ramPercent + "%  " + gib(ramUsedKb) + "/" + gib(ramTotalKb) + "G"
        : "--"

    readonly property color tempColor: tempC >= 80 ? Colors.colRed
                                     : tempC >= 65 ? Colors.colYellow
                                     : Colors.colFg
    readonly property color cpuColor: cpuPercent >= 90 ? Colors.colRed
                                    : cpuPercent >= 60 ? Colors.colYellow
                                    : Colors.colFg
    readonly property color ramColor: ramPercent >= 90 ? Colors.colRed
                                    : ramPercent >= 75 ? Colors.colYellow
                                    : Colors.colFg

    function gib(kb) {
        return (kb / 1048576).toFixed(1)
    }

    // 10-cell bar, e.g. ██████░░░░
    function bar(pct) {
        let n = Math.max(0, Math.min(10, Math.round(pct / 10)))
        return "█".repeat(n) + "░".repeat(10 - n)
    }

    // ── sampling ──
    property real _prevTotal: 0
    property real _prevIdle: 0

    // /proc/stat gives CPU jiffies (needs two samples for a %), /proc/meminfo gives RAM,
    // hwmon (k10temp / coretemp / zenpower) gives the package temp, thermal_zone0 as fallback.
    readonly property string statsScript: `
head -n1 /proc/stat
grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
t=
for h in /sys/class/hwmon/hwmon*; do
  case "$(cat "$h/name" 2>/dev/null)" in
    k10temp|coretemp|zenpower|cpu_thermal) t=$(cat "$h/temp1_input" 2>/dev/null); break;;
  esac
done
[ -z "$t" ] && t=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null)
echo "T $t"
`

    function parseStats(out) {
        const lines = out.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()

            if (line.startsWith("cpu ")) {
                const f = line.split(/\s+/).slice(1)
                let total = 0
                for (let j = 0; j < 8 && j < f.length; j++) total += parseFloat(f[j])
                const idle = parseFloat(f[3]) + parseFloat(f[4])
                if (root._prevTotal > 0 && total > root._prevTotal) {
                    const dt = total - root._prevTotal
                    const di = idle - root._prevIdle
                    root.cpuPercent = Math.max(0, Math.min(100, Math.round(100 * (1 - di / dt))))
                }
                root._prevTotal = total
                root._prevIdle = idle
            } else if (line.startsWith("MemTotal:")) {
                root.ramTotalKb = parseFloat(line.split(/\s+/)[1])
            } else if (line.startsWith("MemAvailable:")) {
                root.ramAvailKb = parseFloat(line.split(/\s+/)[1])
            } else if (line.startsWith("T ")) {
                const v = parseFloat(line.substring(2))
                root.tempMilli = isNaN(v) ? -1 : v
            }
        }
    }

    onPollingChanged: {
        if (!polling) {
            _prevTotal = 0
            _prevIdle = 0
            cpuPercent = -1
        }
    }

    Process {
        id: statsProc
        command: ["sh", "-c", root.statsScript]
        stdout: StdioCollector {
            onStreamFinished: root.parseStats(text)
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.polling
        triggeredOnStart: true
        onTriggered: {
            if (!statsProc.running) statsProc.running = true
        }
    }

    // ── bar icon ──
    Text {
        id: iconText
        anchors.centerIn: parent
        text: root.icon
        color: root.hovered ? Colors.colCyan : Colors.colFg
        font.family: root.fontFamily
        font.pixelSize: 14
    }
}

