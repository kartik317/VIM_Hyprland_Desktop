import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import "../theme"

Scope {
    id: root

    // battery (UPower reports percentage as 0..1)
    readonly property var bat: UPower.displayDevice
    readonly property int batPercent: bat ? Math.round(bat.percentage * 100) : 0
    readonly property bool batCharging: bat
        && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged)
    readonly property bool batLow: batPercent <= 15 && !batCharging

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
    readonly property int barHeight: 22
    readonly property int gap: 4

    property string modeOverride: ""          // set via IPC: qs ipc call bar setMode INSERT
    readonly property var active: ToplevelManager.activeToplevel
    readonly property string mode: modeOverride !== ""
        ? modeOverride
        : ((active && active.fullscreen) ? "FULL" : "NORMAL")
    property string whichPopup: ""    // popup opened by keybind: "wifi" | "volume" | "clock" | "media" | ""

    function modeColor(m) {
        if (m === "INSERT") return Colors.colGreen
        if (m === "VISUAL") return Colors.colMagenta
        if (m === "COMMAND") return Colors.colYellow
        if (m === "FULL") return Colors.colFg
        return Colors.colCyan
    }

    IpcHandler {
        target: "bar"
        function setMode(name: string): void {
            var m = name.toUpperCase()
            root.modeOverride = (m === "NORMAL") ? "" : m
        }
        function togglePopup(name: string): void {
            root.whichPopup = (root.whichPopup === name) ? "" : name
        }
    }

    // message shown in the bar after a command (errors and confirmations)
    property string cmdMessage: ""
    property bool cmdIsError: false

    function flash(msg, isError) {
        cmdIsError = isError
        cmdMessage = msg
        errorTimer.restart()
    }

    // command history (newest first, max 10, persisted)
    readonly property int historyMax: 10
    property var history: []
    property int histIndex: -1       // -1 = not browsing
    property string histDraft: ""    // what was typed before browsing

    FileView {
        id: historyFile
        path: Quickshell.env("HOME") + "/.config/quickshell/cmd-history.txt"
        printErrors: false           // file won't exist on first run
        onLoaded: {
            root.history = text().split("\n")
                .filter(function(l) { return l !== "" })
                .slice(0, root.historyMax)
        }
    }

    function pushHistory(cmd) {
        var h = history.filter(function(c) { return c !== cmd })   // no duplicates
        h.unshift(cmd)
        history = h.slice(0, historyMax)
        historyFile.setText(history.join("\n") + "\n")
    }

    //  barrule
    function parseRuleValue(type, s) {
        if (type === "bool") {
            if (s === "true" || s === "on" || s === "1") return true
            if (s === "false" || s === "off" || s === "0") return false
            return undefined
        }
        if (type === "number") {
            var n = Number(s)
            return isNaN(n) ? undefined : n
        }
        return s
    }

    function runBarRule(argString) {
        var parts = argString.split(/\s+/).filter(function(p) { return p !== "" })
        var sub = parts[0] || ""

        if (sub === "set") {
            if (parts.length < 3) { flash("usage: barrule set <rule> <value>", true); return }
            var key = parts[1]
            if (!Settings.types.hasOwnProperty(key)) { flash("unknown rule: " + key, true); return }
            var val = parseRuleValue(Settings.types[key], parts.slice(2).join(" "))
            if (val === undefined) { flash(key + " expects " + Settings.types[key], true); return }

            Settings.set(key, val)
            flash(key + " -> " + val, false)
        } else if (sub === "get") {
            var k = parts[1] || ""
            if (!Settings.types.hasOwnProperty(k)) { flash("unknown rule: " + k, true); return }
            flash(k + " = " + Settings.get(k), false)
        } else {
            flash("usage: barrule set|get <rule> [value]", true)
        }
    }

    // name -> args passed to `qs ipc call`
    readonly property var commands: ({
        "al": { args: ["applauncher", "toggle"] },
        "ws": { args: ["wallpaper-switcher", "toggle"] },
        "lws": { args: ["live-wallpaper-switcher", "toggle"] },
        "lock": { args: ["lockscreen", "lock"] },
        "pw": { args: ["powermenu", "toggle"] },
        "cb": { args: ["clipboard", "toggle"] }
    })

    readonly property var terminal: ["kitty", "-e"]

    function runCommand(raw) {
        var name = raw.trim()
        modeOverride = ""                       // back to NORMAL first, so the new window can take focus
        histIndex = -1
        if (name === "") return
        pushHistory(name)

        // kitty <command>  ->  run inside a kitty window
        if (name === "kitty" || name.indexOf("kitty ") === 0) {
            var tcmd = name.substring(5).trim()
            Quickshell.execDetached(tcmd === ""
                ? ["kitty"]
                : ["kitty", "sh", "-c", tcmd])
            return
        }

        // exec <command>  ->  run directly, no terminal (reboot, shutdown)
        if (name === "exec" || name.indexOf("exec ") === 0) {
            var cmd = name.substring(4).trim()
            if (cmd === "") {
                flash("usage: exec <command>", true)
                return
            }
            Quickshell.execDetached(["sh", "-c", cmd])
            return
        }

        // barrule set <rule> <value>
        if (name === "barrule" || name.indexOf("barrule ") === 0) {
            runBarRule(name.substring(7).trim())
            return
        }

        // otherwise: built-in qs ipc commands
        if (!commands.hasOwnProperty(name)) {
            flash("unknown command: " + name, true)
            return
        }
        Quickshell.execDetached(["qs", "ipc", "call"].concat(commands[name].args))
    }

    Timer {
        id: errorTimer
        interval: 3000
        onTriggered: root.cmdMessage = ""
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            readonly property bool focusedHere: Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === modelData.name
            readonly property string whichPopupOnCurrentMoniter: focusedHere ? root.whichPopup : ""
            WlrLayershell.namespace: "qsbar"
            WlrLayershell.keyboardFocus: (root.mode === "COMMAND" && focusedHere)
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None
            screen: modelData

            anchors {
                left: true
                right: true
                bottom: true
            }
            margins {
                left: root.gap
                right: root.gap
                bottom: root.gap
            }

            implicitHeight: root.barHeight
            color: Settings.transparency ? Qt.alpha(Colors.colBg, 0.65) : Colors.colBg

            RowLayout {
                anchors.fill: parent
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                spacing: 0

                // mode block
                Rectangle {
                    Layout.fillHeight: true
                    implicitWidth: modeText.implicitWidth + 16
                    color: root.modeColor(root.mode)

                    Text {
                        id: modeText
                        anchors.centerIn: parent
                        text: root.mode
                        color: Colors.colBg
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSize
                        font.bold: true
                    }
                }

                Workspaces {}

                // Active window title
                Text {
                    id: windowTitle
                    Layout.fillWidth: !cmdLine.visible
                    Layout.maximumWidth: cmdLine.visible ? bar.width * 0.4 : Number.POSITIVE_INFINITY
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: root.active
                        ? (root.active.title !== "" ? root.active.title : root.active.appId)
                        : ""
                    color: Colors.colFg
                    font.family: root.fontFamily
                    font.pixelSize: root.fontSize
                }

                // command line
                RowLayout {
                    id: cmdLine
                    readonly property bool open: bar.focusedHere && root.mode === "COMMAND"
                    visible: open || (bar.focusedHere && root.cmdMessage !== "")
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    onOpenChanged: {
                        if (open) {
                            root.histIndex = -1
                            cmdInput.text = ""
                            cmdInput.forceActiveFocus()
                        }
                    }

                    Text {
                        visible: cmdLine.open
                        text: ":"
                        color: Colors.colYellow
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSize
                        font.bold: true
                    }

                    TextInput {
                        id: cmdInput
                        visible: cmdLine.open
                        Layout.alignment: Qt.AlignVCenter
                        color: Colors.colFg
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSize
                        cursorVisible: true
                        selectByMouse: false

                        readonly property var matches: Object.keys(root.commands)
                            .concat(["exec ", "kitty ", "barrule set ", "barrule get "])
                            .concat(Object.keys(Settings.types).map(function(r) { return "barrule set " + r + " " }))
                            .filter(function(k) { return k.indexOf(text) === 0 && k !== text })

                        onAccepted: root.runCommand(text)

                        // typing manually cancels history browsing
                        onTextEdited: root.histIndex = -1

                        Keys.onEscapePressed: root.modeOverride = ""
                        Keys.onTabPressed: {
                            if (matches.length > 0) {
                                text = matches[0]
                                cursorPosition = text.length
                            }
                        }

                        // Up = older command, Down = newer command
                        Keys.onUpPressed: {
                            if (root.history.length === 0) return
                            if (root.histIndex === -1) root.histDraft = text
                            if (root.histIndex < root.history.length - 1) root.histIndex++
                            text = root.history[root.histIndex]
                            cursorPosition = text.length
                        }
                        Keys.onDownPressed: {
                            if (root.histIndex === -1) return
                            root.histIndex--
                            text = (root.histIndex === -1) ? root.histDraft : root.history[root.histIndex]
                            cursorPosition = text.length
                        }
                    }

                    // message flash (red = error, green = confirmation)
                    Text {
                        visible: !cmdLine.open && root.cmdMessage !== ""
                        text: root.cmdMessage
                        color: root.cmdIsError ? Colors.colRed : Colors.colGreen
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSize
                    }

                    Item { Layout.fillWidth: true }   // pushes everything else to the right
                }

                MediaControls {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 16
                    popupEnabled: root.mode === "INSERT"
                    forceOpen: bar.whichPopupOnCurrentMoniter === "media"
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize
                }

                Clock {
                    id: clk
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 14
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize
                }
                Popup {
                    target: clk
                    shown: root.mode === "INSERT" && clk.hovered || bar.whichPopupOnCurrentMoniter === "clock"
                    title: Qt.formatDate(clk.viewDate, "MMMM yyyy")
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize

                    MonthCalendar {
                        Layout.alignment: Qt.AlignHCenter
                        year: clk.viewDate.getFullYear()
                        month: clk.viewDate.getMonth()
                        today: clk.now
                        fontFamily: root.fontFamily
                        fontSize: root.fontSize
                    }
                }

                SystemStats {
                    id: stats
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 14
                    fontFamily: root.fontFamily
                    polling: statsPopup.visible
                }
                Popup {
                    id: statsPopup
                    target: stats
                    shown: (root.mode === "INSERT" && stats.hovered) || bar.whichPopupOnCurrentMoniter === "stats"
                    title: stats.icon + "  system"
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize

                    PopupRow { label: "cpu";  value: stats.bar(stats.cpuPercent) + " " + stats.cpuText; valueColor: stats.cpuColor }
                    PopupRow { label: "temp"; value: stats.tempText; valueColor: stats.tempColor }
                    PopupRow { label: "ram";  value: stats.bar(stats.ramPercent) + " " + stats.ramText; valueColor: stats.ramColor }
                }

                Volume {
                    id: vol
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 14
                    compact: true
                    wheelEnabled: root.mode === "INSERT" || bar.whichPopupOnCurrentMoniter === "volume"
                    fontFamily: root.fontFamily
                }
                Popup {
                    target: vol
                    shown: root.mode === "INSERT" && vol.hovered || bar.whichPopupOnCurrentMoniter === "volume"
                    title: vol.icon + "  volume"
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize

                    PopupRow { label: "vol"; value: vol.volBar + " " + vol.outText; valueColor: vol.muted ? Colors.colBrightBlack : Colors.colFg }
                    PopupRow { label: "out"; value: vol.sinkName }
                    PopupRow { label: "in";  value: vol.sourceName + "  " + vol.micText; valueColor: vol.micMuted ? Colors.colBrightBlack : Colors.colFg }
                }

                Network {
                    id: net
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 14
                    compact: true
                    fontFamily: root.fontFamily
                    polling: netPopup.visible
                }
                Popup {
                    id: netPopup
                    target: net
                    shown: root.mode === "INSERT" && net.hovered || bar.whichPopupOnCurrentMoniter === "wifi"
                    title: net.icon + "  " + net.fullName
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize

                    PopupRow { label: "link";   value: net.linkSpeed;          visible: net.active !== null }
                    PopupRow { label: "down";   value: "\u2193 " + net.rxRate; valueColor: Colors.colGreen;  visible: net.active !== null }
                    PopupRow { label: "up";     value: "\u2191 " + net.txRate; valueColor: Colors.colYellow; visible: net.active !== null }
                    PopupRow { label: "signal"; value: net.signalPercent + "%"; visible: net.active !== null }
                }

                // battery block
                Rectangle {
                    visible: root.bat && root.bat.isPresent
                    Layout.fillHeight: true
                    Layout.preferredWidth: visible ? 62 : 0
                    Layout.minimumWidth: visible ? 62 : 0
                    Layout.maximumWidth: visible ? 62 : 0
                    implicitWidth: visible ? 62 : 0
                    color: root.batLow ? Colors.colRed : Colors.colCyan

                    Text {
                        id: batText
                        anchors.centerIn: parent
                        text: (root.batCharging ? "+" : "") + root.batPercent + "%"
                        color: Colors.colBg
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSize
                        font.bold: true
                    }
                }
            }

            // 1px top border, like a Vim window separator
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Colors.colCyan
            }
            // bottom border
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: Colors.colCyan
            }
        }
    }
}
