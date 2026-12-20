import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../theme"

Scope {
    id: root

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
    readonly property int barHeight: 22
    readonly property int gap: 4

    property string modeOverride: ""          // set via IPC: qs ipc call bar setMode INSERT
    readonly property var active: ToplevelManager.activeToplevel
    readonly property string mode: modeOverride !== ""
        ? modeOverride
        : ((active && active.fullscreen) ? "FULL" : "NORMAL")

    // popup opened with a key while in INSERT mode: "media" | "volume" | "wifi" | "clock" | "stats" | ""
    property string keyPopup: ""

    // INSERT mode key -> popup name
    readonly property var popupKeys: ({
        "m": "media",
        "v": "volume",
        "w": "wifi",
        "c": "clock",
        "s": "stats"
    })

    onModeChanged: {
        if (mode !== "INSERT") keyPopup = ""
    }

    function modeColor(m) {
        if (m === "INSERT") return Colors.colGreen
        if (m === "VISUAL") return Colors.colMagenta
        if (m === "COMMAND") return Colors.colYellow
        return Colors.colCyan
    }

    IpcHandler {
        target: "bar"
        function setMode(name: string): void {
            var m = name.toUpperCase()
            root.modeOverride = (m === "NORMAL") ? "" : m
        }
    }

    // message shown in the bar after a command (errors and confirmations)
    property string cmdMessage: ""
    property bool cmdIsError: false

    // persistent calc result, stays until you run `clear`
    property string calcResult: ""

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
    function capFirst(s) {
        return s.charAt(0).toUpperCase() + s.substring(1)
    }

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

    // barrule setTransparency true   /   barrule getTransparency
    function runBarRule(argString) {
        var parts = argString.split(/\s+/).filter(function(p) { return p !== "" })
        var sub = parts[0] || ""

        var isSet = sub.indexOf("set") === 0 && sub.length > 3
        var isGet = sub.indexOf("get") === 0 && sub.length > 3
        if (!isSet && !isGet) {
            flash("usage: barrule set<Rule> <value> | get<Rule>", true)
            return
        }

        // "setMouseHover" -> "mouseHover"
        var key = sub.charAt(3).toLowerCase() + sub.substring(4)
        if (!Settings.types.hasOwnProperty(key)) { flash("unknown rule: " + key, true); return }

        if (isGet) {
            flash(key + " = " + Settings.get(key), false)
            return
        }

        if (parts.length < 2) { flash("usage: barrule set" + capFirst(key) + " <value>", true); return }
        var val = parseRuleValue(Settings.types[key], parts.slice(1).join(" "))
        if (val === undefined) { flash(key + " expects " + Settings.types[key], true); return }

        Settings.set(key, val)
        flash(key + " -> " + val, false)
    }

    // calc: safe expression evaluator (no eval). Supports + - * / % ^ ( ) and decimals.
    function calculate(expr) {
        var clean = expr.replace(/\s+/g, "")
        var tokens = clean.match(/\d*\.?\d+|[-+*\/%^()]/g)
        if (!tokens || tokens.join("") !== clean) return undefined

        var pos = 0
        var bad = false

        function peek() { return tokens[pos] }

        function parseExpr() {
            var v = parseTerm()
            while (peek() === "+" || peek() === "-") {
                var op = tokens[pos++]
                var r = parseTerm()
                v = (op === "+") ? v + r : v - r
            }
            return v
        }

        function parseTerm() {
            var v = parseFactor()
            while (peek() === "*" || peek() === "/" || peek() === "%") {
                var op = tokens[pos++]
                var r = parseFactor()
                if (op === "*") v = v * r
                else if (op === "/") v = v / r
                else v = v % r
            }
            return v
        }

        // unary +/- and right-associative power
        function parseFactor() {
            if (peek() === "-") { pos++; return -parseFactor() }
            if (peek() === "+") { pos++; return parseFactor() }
            var b = parsePrimary()
            if (peek() === "^") { pos++; return Math.pow(b, parseFactor()) }
            return b
        }

        function parsePrimary() {
            var t = tokens[pos++]
            if (t === "(") {
                var v = parseExpr()
                if (tokens[pos++] !== ")") bad = true
                return v
            }
            var n = Number(t)
            if (t === undefined || isNaN(n)) { bad = true; return 0 }
            return n
        }

        var result = parseExpr()
        if (bad || pos !== tokens.length || !isFinite(result)) return undefined
        return Math.round(result * 1e10) / 1e10      // hide float noise (0.1+0.2)
    }

    function runCalc(expr) {
        if (expr === "") { flash("usage: calc <expression>", true); return }
        var r = calculate(expr)
        if (r === undefined) { flash("invalid expression: " + expr, true); return }
        calcResult = expr.replace(/\s+/g, "") + " = " + r
    }

    // name -> args passed to `qs ipc call`
    readonly property var commands: ({
        "al": { args: ["applauncher", "toggle"] },
        "ws": { args: ["wallpaper-switcher", "toggle"] },
        "lws": { args: ["live-wallpaper-switcher", "toggle"] },
        "lock": { args: ["lockscreen", "lock"] },
        "pw": { args: ["powermenu", "toggle"] },
        "cb": { args: ["clipboard", "toggle"] },
        "nc": { args: ["notification-center", "toggle"] }
    })

    // short name -> shell command to launch
    // Don't reuse names from `commands` above 
    readonly property var apps: ({
        "yt": "brave --app-id=agimnkijcaahngcdmfeangaknmldooml",
        "mc": "io.mrarm.mcpelauncher",
        "br": "brave",
        "dc": "discord",
	"ytm": "brave --app-id=cinhimbnkkaeohfgghhklpknlkffjgod",
	"claude": "brave --app-id=fmpnliohjhemenmnlpbfagaolkdacoja"
    })

    readonly property var terminal: ["kitty", "-e"]

    // ---- music visualizer data (one cava process shared by all monitors) ----
    property var cavaValues: []
    readonly property int cavaBars: 64

    Process {
        id: cava
        running: Settings.musicVisualizer
        command: ["sh", "-c",
            "f=\"${XDG_RUNTIME_DIR:-/tmp}/qs-cava.conf\"; "
            + "printf '[general]\\nbars = " + root.cavaBars + "\\nframerate = 30\\n"
            + "[input]\\nmethod = pulse\\nsource = auto\\n"
            + "[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\n"
            + "ascii_max_range = 100\\nbar_delimiter = 59\\nframe_delimiter = 10\\n' > \"$f\"; "
            + "exec cava -p \"$f\""]

        stdout: SplitParser {
            onRead: function(data) {
                root.cavaValues = data.split(";")
                    .filter(function(s) { return s !== "" })
                    .map(function(s) { return Number(s) })
            }
        }

        onRunningChanged: if (!running) root.cavaValues = []
    }

    function runCommand(raw) {
        var name = raw.trim()
        modeOverride = ""                       // back to NORMAL first, so the new window can take focus
        histIndex = -1
        if (name === "") return
        pushHistory(name)

        // clear  ->  remove the calc result (and any message) from the bar
        if (name === "clear") {
            calcResult = ""
            cmdMessage = ""
            errorTimer.stop()
            return
        }

        // calc <expression>  ->  show the result in the bar until `clear`
        if (name === "calc" || name.indexOf("calc ") === 0) {
            runCalc(name.substring(4).trim())
            return
        }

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

        // barrule set<Rule> <value>
        if (name === "barrule" || name.indexOf("barrule ") === 0) {
            runBarRule(name.substring(7).trim())
            return
        }

        // built-in qs ipc commands
        if (commands.hasOwnProperty(name)) {
            Quickshell.execDetached(["qs", "ipc", "call"].concat(commands[name].args))
            return
        }

        // app shortcuts: "yt" or "yt extra args" (extra args get appended)
        var first = name.split(/\s+/)[0]
        if (apps.hasOwnProperty(first)) {
            var extra = name.substring(first.length).trim()
            Quickshell.execDetached(["sh", "-c", apps[first] + (extra !== "" ? " " + extra : "")])
            return
        }

        flash("unknown command: " + name, true)
    }

    Timer {
        id: errorTimer
        interval: 3000
        onTriggered: root.cmdMessage = ""
    }

    // VISUAL mode: fullscreen drawing overlay. Windows only exist while in VISUAL,
    // so everything drawn is discarded the moment the mode changes.
    Variants {
        model: root.mode === "VISUAL" ? Quickshell.screens : []

        VisualCanvas {
            fontFamily: root.fontFamily
            fontSize: root.fontSize
            hasFocus: Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === modelData.name
            onExitRequested: root.modeOverride = ""
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            readonly property bool focusedHere: Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === modelData.name
            readonly property string keyPopupHere: focusedHere ? root.keyPopup : ""
            readonly property bool hoverEnabled: root.mode === "INSERT" && Settings.mouseHover

            WlrLayershell.namespace: "qsbar"
            // COMMAND needs the keyboard for typing, INSERT needs it for popup keys
            WlrLayershell.keyboardFocus: ((root.mode === "COMMAND" || root.mode === "INSERT") && focusedHere)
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

            // INSERT mode key handling (m / v / w / c / s toggle popups, Esc leaves INSERT)
            Item {
                id: keyCatcher
                focus: true

                Keys.onPressed: function(event) {
                    if (root.mode !== "INSERT") return

                    if (event.key === Qt.Key_Escape) {
                        root.keyPopup = ""
                        root.modeOverride = ""
                        event.accepted = true
                        return
                    }

                    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return

                    var popup = root.popupKeys[event.text.toLowerCase()]
                    if (popup !== undefined) {
                        root.keyPopup = (root.keyPopup === popup) ? "" : popup
                        event.accepted = true
                    }
                }
            }

            // grab focus when entering INSERT (cmdInput takes it in COMMAND)
            Connections {
                target: root
                function onModeChanged() {
                    if (root.mode === "INSERT" && bar.focusedHere) keyCatcher.forceActiveFocus()
                }
            }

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
                    // when the visualizer is on, the title only takes its own width
                    // so the visualizer can use the space that's left
                    Layout.fillWidth: !cmdLine.visible && !Settings.musicVisualizer
                    Layout.maximumWidth: (cmdLine.visible || Settings.musicVisualizer)
                        ? bar.width * 0.4
                        : Number.POSITIVE_INFINITY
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
                    // calc result is shown on every monitor until cleared;
                    // flash messages only on the focused one
                    visible: open
                        || (bar.focusedHere && root.cmdMessage !== "")
                        || root.calcResult !== ""
                    // while typing it takes all the space; otherwise it only stretches
                    // if the visualizer isn't there to use the leftover room
                    Layout.fillWidth: open || !Settings.musicVisualizer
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

                        // what can be completed at the word the cursor is on
                        function candidates() {
                            var firstSpace = text.indexOf(" ")

                            // first word: command names
                            if (firstSpace === -1)
                                return Object.keys(root.commands)
                                    .concat(Object.keys(root.apps))
                                    .concat(["exec", "kitty", "barrule", "calc", "clear"])

                            // second word of barrule: setX / getX
                            if (text.substring(0, firstSpace) !== "barrule"
                                    || text.indexOf(" ", firstSpace + 1) !== -1)
                                return []

                            var keys = Object.keys(Settings.types)
                            return keys.map(function(r) { return "set" + root.capFirst(r) })
                                .concat(keys.map(function(r) { return "get" + root.capFirst(r) }))
                        }

                        function completeTab() {
                            var start = text.lastIndexOf(" ") + 1
                            var partial = text.substring(start)
                            var low = partial.toLowerCase()

                            var m = candidates().filter(function(c) {
                                return c.toLowerCase().indexOf(low) === 0
                            })
                            if (m.length === 0) return

                            // longest common prefix of all matches
                            var common = m[0]
                            for (var i = 1; i < m.length; i++) {
                                var j = 0
                                while (j < common.length && j < m[i].length && common.charAt(j) === m[i].charAt(j)) j++
                                common = common.substring(0, j)
                            }
                            if (common.length < partial.length) return

                            var out = text.substring(0, start) + common
                            var takesArg = common === "exec" || common === "kitty" || common === "calc"
                                || common === "barrule" || common.indexOf("set") === 0
                            if (m.length === 1 && takesArg) out += " "

                            text = out
                            cursorPosition = text.length
                        }

                        onAccepted: root.runCommand(text)

                        // typing manually cancels history browsing
                        onTextEdited: root.histIndex = -1

                        Keys.onEscapePressed: root.modeOverride = ""
                        Keys.onTabPressed: completeTab()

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

                    // message flash (red = error, green = confirmation),
                    // falls back to the persistent calc result (cyan)
                    Text {
                        Layout.leftMargin: 0
                        visible: !cmdLine.open && (root.cmdMessage !== "" || root.calcResult !== "")
                        text: root.cmdMessage !== "" ? root.cmdMessage : root.calcResult
                        color: root.cmdMessage !== ""
                            ? (root.cmdIsError ? Colors.colRed : Colors.colGreen)
                            : Colors.colCyan
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSize
                    }

                    Item { Layout.fillWidth: true }   // pushes everything else to the right
                }

                // music visualizer: fills whatever space is left after the window title.
                MusicVisualizer {
                    visible: Settings.musicVisualizer && !cmdLine.open
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    Layout.topMargin: 3
                    Layout.bottomMargin: 3
                    values: root.cavaValues
                }

                MediaControls {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 14
                    popupEnabled: bar.hoverEnabled
                    forceOpen: bar.keyPopupHere === "media"
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize
                }

                Clock {
                    id: clk
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 12
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize
                }
                Popup {
                    target: clk
                    shown: (bar.hoverEnabled && clk.hovered) || bar.keyPopupHere === "clock"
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
                    shown: (bar.hoverEnabled && stats.hovered) || bar.keyPopupHere === "stats"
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
                    wheelEnabled: bar.hoverEnabled || bar.keyPopupHere === "volume"
                    fontFamily: root.fontFamily
                }
                Popup {
                    target: vol
                    shown: (bar.hoverEnabled && vol.hovered) || bar.keyPopupHere === "volume"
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
                    shown: (bar.hoverEnabled && net.hovered) || bar.keyPopupHere === "wifi"
                    title: net.icon + "  " + net.fullName
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize

                    PopupRow { label: "link";   value: net.linkSpeed;          visible: net.active !== null }
                    PopupRow { label: "down";   value: "\u2193 " + net.rxRate; valueColor: Colors.colGreen;  visible: net.active !== null }
                    PopupRow { label: "up";     value: "\u2191 " + net.txRate; valueColor: Colors.colYellow; visible: net.active !== null }
                    PopupRow { label: "signal"; value: net.signalPercent + "%"; visible: net.active !== null }
                }

                // battery block (see Battery.qml)
                Battery {
                    fontFamily: root.fontFamily
                    fontSize: root.fontSize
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
