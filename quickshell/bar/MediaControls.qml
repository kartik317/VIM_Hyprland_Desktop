import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import "../theme"

// Music icon for the bar. When popupEnabled is true (music mode), hovering it opens a float with
// album art, track info and controls. The float stays open while the pointer is over the icon OR
// the float itself, so the buttons are clickable.
//
//   MediaControls {
//       popupEnabled: root.mode === "MUSIC"
//       fontFamily: root.fontFamily
//   }
MouseArea {
    id: root
    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12
    property bool popupEnabled: false   // bar sets this to (mode === "MUSIC")
    property bool forceOpen: false      // keybind/IPC: open regardless of hover or mode

    readonly property bool hovered: root.containsMouse

    // ── keep-open logic: bridge the few px between the icon and the float ──
    property bool open: false
    readonly property bool wantOpen: popupEnabled && (root.containsMouse || float.cardHovered)
    onWantOpenChanged: {
        if (wantOpen) {
            hideTimer.stop()
            open = true
        } else {
            hideTimer.restart()
        }
    }
    Timer {
        id: hideTimer
        interval: 200
        onTriggered: root.open = false
    }

    // ── bar icon ──
    Text {
        id: icon
        anchors.centerIn: parent
        text: String.fromCodePoint(0xF075A)
        color: !MediaState.hasPlayer ? Colors.colBrightBlack
             : (MediaState.isPlaying || root.hovered) ? Colors.colCyan
             : Colors.colFg
        font.family: root.fontFamily
        font.pixelSize: 14
    }

    // ── terminal-style button used in the float ──
    component MediaButton: Rectangle {
        id: btn
        property string glyph: ""
        property bool lit: false        // "on" state (shuffle / loop)
        property bool dim: false        // unavailable
        property string fontFamily: "JetBrainsMono Nerd Font"
        signal activated()

        Layout.preferredWidth: 30
        Layout.preferredHeight: 24
        radius: 0
        color: (area.containsMouse && !btn.dim) ? Colors.colCyan : "transparent"

        Text {
            anchors.centerIn: parent
            text: btn.glyph
            font.family: btn.fontFamily
            font.pixelSize: 14
            color: (area.containsMouse && !btn.dim) ? Colors.colBg
                 : btn.dim ? Colors.colBrightBlack
                 : btn.lit ? Colors.colCyan
                 : Colors.colFg
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btn.dim ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: {
                if (!btn.dim) btn.activated()
            }
        }
    }

    // ── the float ──
    Popup {
        id: float
        target: root
        shown: root.forceOpen || (root.popupEnabled && root.open)
        minWidth: 270
        fontFamily: root.fontFamily
        fontSize: root.fontSize

        // album art + track info
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 72
                Layout.preferredHeight: 72
                radius: 0
                color: Colors.colBg
                border.width: 1
                border.color: Colors.colBrightBlack

                Image {
                    id: art
                    anchors.fill: parent
                    anchors.margins: 1
                    source: MediaState.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 144
                    sourceSize.height: 144
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: String.fromCodePoint(0xF075A)
                    color: Colors.colBrightBlack
                    font.family: root.fontFamily
                    font.pixelSize: 26
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 170
                    text: MediaState.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Colors.colFg
                    font.family: root.fontFamily
                    font.pixelSize: root.fontSize
                    font.bold: true
                }

                Text {
                    visible: MediaState.artist !== ""
                    Layout.fillWidth: true
                    Layout.maximumWidth: 170
                    text: MediaState.artist
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Colors.colBrightBlack
                    font.family: root.fontFamily
                    font.pixelSize: root.fontSize
                }

                Text {
                    visible: MediaState.hasPlayer
                    Layout.fillWidth: true
                    Layout.maximumWidth: 170
                    text: "[" + MediaState.playerName(MediaState.activePlayer) + "]"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Colors.colCyan
                    font.family: root.fontFamily
                    font.pixelSize: root.fontSize
                }
            }
        }

        // separator
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Colors.colBrightBlack
        }

        // controls: [player]   [prev][play][next]   [loop][shuffle]
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            MediaButton {
                glyph: "\uf443"
                fontFamily: root.fontFamily
                dim: MediaState.players.length <= 1
                onActivated: MediaState.cyclePlayer()
            }

            Item { Layout.fillWidth: true }

            MediaButton {
                glyph: "\udb81\udcae"
                fontFamily: root.fontFamily
                dim: !MediaState.canGoPrevious
                onActivated: MediaState.previous()
            }
            MediaButton {
                glyph: MediaState.isPlaying ? String.fromCodePoint(0xF03E4) : "\udb81\udc0a"
                fontFamily: root.fontFamily
                lit: MediaState.isPlaying
                dim: !MediaState.hasPlayer
                onActivated: MediaState.togglePlaying()
            }
            MediaButton {
                glyph: "\udb81\udcad"
                fontFamily: root.fontFamily
                dim: !MediaState.canGoNext
                onActivated: MediaState.next()
            }

            Item { Layout.fillWidth: true }

            MediaButton {
                glyph: MediaState.loopStatus === MprisLoopState.Track ? "\udb81\udc58" : "\udb81\udc56"
                fontFamily: root.fontFamily
                lit: MediaState.loopStatus !== MprisLoopState.None
                dim: !MediaState.hasPlayer
                onActivated: MediaState.cycleLoop()
            }
            MediaButton {
                glyph: "\udb81\udc9d"
                fontFamily: root.fontFamily
                lit: MediaState.shuffleOn
                dim: !MediaState.hasPlayer
                onActivated: MediaState.toggleShuffle()
            }
        }
    }
}

