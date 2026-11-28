import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../theme"

Scope {
    PanelWindow {
        id: win

        visible: NotificationState.popups.length > 0
        color: "transparent"

        // Anchor only to bottom so Hyprland centers it horizontally,
        // and ignore exclusive zone so tiled windows never resize.
        anchors {
            bottom: true
        }
        margins {
            bottom: 30
        }
        exclusionMode: ExclusionMode.Ignore

        implicitWidth: 360
        implicitHeight: stack.height

        WlrLayershell.namespace: "notificationtoast"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        readonly property string mono: "JetBrainsMono Nerd Font"
        readonly property color crit: "#ff5555"
        readonly property color dim: Qt.rgba(Colors.colFg.r, Colors.colFg.g, Colors.colFg.b, 0.55)

        Column {
            id: stack
            width: win.implicitWidth
            anchors.bottom: parent.bottom
            spacing: 4

            Repeater {
                model: ScriptModel {
                    values: NotificationState.popups
                }

                delegate: Rectangle {
                    id: toast

                    required property var modelData

                    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                    readonly property bool low: modelData.urgency === NotificationUrgency.Low

                    width: stack.width
                    height: col.height + 12
                    radius: 0
		    color: Settings.transparency ? Qt.alpha(Colors.colBg, 0.65) : Colors.colBg
                    border.width: 1
                    border.color: critical ? win.crit : Colors.colCyan

                    Timer {
                        interval: toast.critical ? 10000
                                : (toast.modelData.expireTimeout > 0
                                   ? toast.modelData.expireTimeout * 1000 : 5000)
                        running: !area.containsMouse
                        onTriggered: NotificationState.removePopup(toast.modelData)
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function (mouse) {
                            if (mouse.button === Qt.RightButton)
                                toast.modelData.dismiss()
                            else
                                NotificationState.removePopup(toast.modelData)
                        }
                    }

                    Column {
                        id: col
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 6
                        }
                        spacing: 2

                        Row {
                            spacing: 6

                            Rectangle {
                                width: tagText.implicitWidth + 6
                                height: 14
                                radius: 0
                                color: toast.critical ? win.crit
                                     : toast.low ? win.dim
                                     : Colors.colCyan

                                Text {
                                    id: tagText
                                    anchors.centerIn: parent
                                    text: toast.critical ? "CRIT" : toast.low ? "LOW" : "INFO"
                                    color: Colors.colBg
                                    font.family: win.mono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: toast.modelData.appName.toLowerCase()
                                color: Colors.colFg
                                font.family: win.mono
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            width: col.width
                            visible: text.length > 0
                            text: toast.modelData.summary
                            color: Colors.colFg
                            font.family: win.mono
                            font.pixelSize: 12
                            font.bold: true
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                        Text {
                            width: col.width
                            visible: text.length > 0
                            text: toast.modelData.body
                            textFormat: Text.PlainText
                            color: win.dim
                            font.family: win.mono
                            font.pixelSize: 11
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
