import Quickshell
import Quickshell.Wayland
import QtQuick
import "../theme"

PanelWindow {
    id: root
    property var screen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: ClipboardState.reallyVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "clipboard"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    margins {
        bottom: 2
    }

    mask: Region {
        item: ClipboardState.reallyVisible ? maskCover : null
    }

    Item {
        id: maskCover
        anchors.fill: parent
    }

    color: "transparent"

    function navigate(delta) {
        const len = ClipboardState.filtered.length;
        if (len === 0)
            return;
        ClipboardState.selected = (ClipboardState.selected + delta + len) % len;
        listView.positionViewAtIndex(ClipboardState.selected, ListView.Contain);
    }

    Connections {
        target: ClipboardState
        function onReallyVisibleChanged() {
            if (ClipboardState.reallyVisible) {
                searchInput.text = ClipboardState.search;
                ClipboardState.selected = 0;
                searchInput.forceActiveFocus();
            }
        }
    }

    readonly property color accentFill: Colors.colBlue
    readonly property color fgDim: Qt.rgba(Colors.colFg.r, Colors.colFg.g, Colors.colFg.b, 0.6)

    // Panel geometry
    readonly property int maxVisible: 8
    readonly property int itemH: 32
    readonly property int panelW: 460
    readonly property int visibleRows: ClipboardState.filtered.length > 0
        ? Math.min(ClipboardState.filtered.length, maxVisible)
        : 1
    readonly property int panelH: 64 + visibleRows * itemH

    // Click outside to close
    MouseArea {
        anchors.fill: parent
        enabled: ClipboardState.reallyVisible
        onClicked: ClipboardState.close()
    }

    // Panel
    Rectangle {
        id: panelBorder
        width: root.panelW
        height: root.panelH

        anchors {
            bottom: parent.bottom
            bottomMargin: 0
            horizontalCenter: parent.horizontalCenter
        }
        visible: ClipboardState.reallyVisible

        color: "transparent"
        border.color: Colors.colCyan
        border.width: 1
        radius: 0

        Rectangle {
            id: panel
            anchors.fill: parent
            anchors.margins: 1
            color: Settings.transparency ? Qt.alpha(Colors.colBg, 0.65) : Colors.colBg
            radius: 0
            clip: true

            // Content
            Column {
                anchors {
                    top: parent.top
                    topMargin: 10
                    left: parent.left
                    leftMargin: 10
                    right: parent.right
                    rightMargin: 10
                }

                // Search box
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: 0
                    color: Qt.rgba(1, 1, 1, 0.03)
                    border.color: searchInput.activeFocus ? Colors.colCyan : Colors.colBlue
                    border.width: 1

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: 10
                            rightMargin: 10
                        }
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ">"
                            color: Colors.colCyan
                            font {
                                pixelSize: 13
                                family: "JetBrainsMono Nerd Font"
                                weight: Font.Bold
                            }
                        }

                        Item {
                            width: parent.width - 54
                            height: parent.height

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                color: Colors.colFg
                                selectionColor: root.accentFill
                                selectedTextColor: Colors.colBg
                                cursorVisible: true
                                selectByMouse: false
                                font {
                                    pixelSize: 13
                                    family: "JetBrainsMono Nerd Font"
                                }
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true

                                onTextChanged: {
                                    ClipboardState.search = text;
                                    ClipboardState.selected = 0;
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "grep history..."
                                    font: parent.font
                                    color: Colors.colFg
                                    opacity: 0.55
                                    visible: parent.text.length === 0
                                }

                                Keys.onPressed: function (event) {
                                    if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier))) {
                                        root.navigate(-1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier))) {
                                        root.navigate(1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (ClipboardState.filtered.length > 0)
                                            ClipboardState.copyEntry(ClipboardState.filtered[ClipboardState.selected].line);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Delete) {
                                        if (ClipboardState.filtered.length > 0)
                                            ClipboardState.deleteEntry(ClipboardState.filtered[ClipboardState.selected].line);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_D && (event.modifiers & Qt.ControlModifier)) {
                                        ClipboardState.wipeAll();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Escape) {
                                        ClipboardState.close();
                                        event.accepted = true;
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    width: 1
                    height: 8
                }

                // Clipboard list
                ListView {
                    id: listView
                    width: parent.width
                    height: root.visibleRows * root.itemH
                    model: ClipboardState.filtered
                    currentIndex: ClipboardState.selected
                    clip: true
                    interactive: false

                    Text {
                        anchors.centerIn: parent
                        visible: ClipboardState.filtered.length === 0
                        text: ClipboardState.entries.length === 0 ? "[ CLIPBOARD EMPTY ]" : "[ NO MATCHES ]"
                        color: Colors.colFg
                        opacity: 0.4
                        font {
                            pixelSize: 12
                            family: "JetBrainsMono Nerd Font"
                        }
                    }

                    delegate: Item {
                        id: clipRow
                        width: listView.width
                        height: root.itemH

                        required property int index
                        required property var modelData

                        readonly property bool sel: ClipboardState.selected === index

                        Rectangle {
                            anchors.fill: parent
                            radius: 0
                            color: clipRow.sel ? root.accentFill : "transparent"

                            Row {
                                anchors {
                                    fill: parent
                                    leftMargin: 8
                                    rightMargin: 8
                                }
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clipRow.sel ? ">" : " "
                                    color: clipRow.sel ? Colors.colBg : Colors.colBlue
                                    font {
                                        pixelSize: 12
                                        family: "JetBrainsMono Nerd Font"
                                        weight: Font.Bold
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(clipRow.index + 1).padStart(2, "0")
                                    color: clipRow.sel ? Colors.colBg : Colors.colCyan
                                    font {
                                        pixelSize: 11
                                        family: "JetBrainsMono Nerd Font"
                                    }
                                }

                                Text {
                                    width: parent.width - 58
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clipRow.modelData.text
                                    elide: Text.ElideRight
                                    font {
                                        pixelSize: 12
                                        family: "JetBrainsMono Nerd Font"
                                        weight: clipRow.sel ? Font.Bold : Font.Normal
                                    }
                                    color: clipRow.sel ? Colors.colBg : Colors.colFg
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
