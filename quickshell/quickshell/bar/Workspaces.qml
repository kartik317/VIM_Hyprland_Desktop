import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "../theme"

RowLayout {
    spacing: 0
    readonly property int fontSize: 12
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    Repeater {
	model: Hyprland.workspaces

	delegate: Rectangle {
	    id: ws
	    required property var modelData
	    readonly property bool focused: Hyprland.focusedWorkspace
	    && Hyprland.focusedWorkspace.id === modelData.id

	    visible: modelData.id > 0
	    Layout.fillHeight: true
	    implicitWidth: visible ? wsText.implicitWidth + 14 : 0
	    color: focused ? Colors.colFg : Colors.colBg

	    Text {
		id: wsText
		anchors.centerIn: parent
		text: ws.modelData.id
		color: ws.focused ? Colors.colBg : Colors.colBrightBlack
		font.family: root.fontFamily
		font.pixelSize: root.fontSize
	    }
	}
    }
}
