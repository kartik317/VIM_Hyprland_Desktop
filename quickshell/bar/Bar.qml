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

    // ── state ──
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

    property string cmdError: ""

    // name -> args passed to `qs ipc call`
    readonly property var commands: ({
	"al": { args: ["applauncher", "toggle"] },
	"ws": { args: ["wallpaper-switcher", "toggle"] },
	"lws": { args: ["live-wallpaper-switcher", "toggle"] },
	"lock": { args: ["lockscreen", "lock"] },
	"pw": { args: ["powermenu", "toggle"] }
    })

    // how to launch a command inside a terminal (change to yours)
    readonly property var terminal: ["kitty", "-e"]

    function flashError(msg) {
	cmdError = msg
	errorTimer.restart()
    }

    function runCommand(raw) {
	var name = raw.trim()
	modeOverride = ""                       // back to NORMAL first, so the new window can take focus
	if (name === "") return

	// kitty <command>  ->  run inside a kitty window (bare "kitty" just opens one)
	if (name === "kitty" || name.indexOf("kitty ") === 0) {
	    var tcmd = name.substring(5).trim()
	    Quickshell.execDetached(tcmd === ""
	    ? ["kitty"]
	    : ["kitty", "sh", "-c", tcmd])
	    return
	}

	// exec <command>  ->  run directly, no terminal (reboot, shutdown, ...)
	if (name === "exec" || name.indexOf("exec ") === 0) {
	    var cmd = name.substring(4).trim()
	    if (cmd === "") {
		flashError("usage: exec <command>")
		return
	    }
	    Quickshell.execDetached(["sh", "-c", cmd])
	    return
	}

	// otherwise: built-in qs ipc commands
	if (!commands.hasOwnProperty(name)) {
	    flashError("unknown command: " + name)
	    return
	}
	Quickshell.execDetached(["qs", "ipc", "call"].concat(commands[name].args))
    }

    Timer {
	id: errorTimer
	interval: 1500
	onTriggered: root.cmdError = ""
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
	    color: Qt.alpha(Colors.colBg, 0.65)

	    RowLayout {
		anchors.fill: parent
		anchors.topMargin: 1
		anchors.bottomMargin: 1
		spacing: 0

		// ── mode block ──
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
		    visible: open || (bar.focusedHere && root.cmdError !== "")
		    Layout.fillWidth: true
		    Layout.fillHeight: true
		    spacing: 0

		    onOpenChanged: {
			if (open) {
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

			readonly property var matches: Object.keys(root.commands).concat(["exec ", "kitty "])
			.filter(function(k) { return k.indexOf(text) === 0 && k !== text })

			onAccepted: root.runCommand(text)
			Keys.onEscapePressed: root.modeOverride = ""
			Keys.onTabPressed: {
			    if (matches.length > 0) {
				text = matches[0]
				cursorPosition = text.length
			    }
			}
		    }
		    // error flash
		    Text {
			visible: !cmdLine.open && root.cmdError !== ""
			text: root.cmdError
			color: Colors.colRed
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

		// ── battery block (takes the place of Vim's line:col ruler) ──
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
