import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"

//   Popup {
//       target: someItem                 // item to attach to
//       shown: someCondition             // when to show it
//       title: "wifi  MyNetwork"         // optional first line + separator
//       popupRow { label: "link"; value: "866 Mbit/s" }
//       Text { text: "anything else" }   // any children go in the body
//   }
//
// Must be declared inside a window (PanelWindow etc.). Uses an xdg-popup, so no layer-shell
// input mask is needed.
PopupWindow {
    id: float

    // ── api ──
    property Item target
    property bool shown: false
    // true = pointer passes straight through the card, so it never takes input or keyboard focus.
    // Set false on a popup that has clickable content (it will then be able to steal focus).
    property bool clickThrough: true
    property string title: ""
    property color titleColor: Colors.colCyan
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12
    property int minWidth: 180
    property int gap: 4                                      // space between target and card
    property int anchorEdges: Edges.Top | Edges.Right        // corner of target to attach to
    property int anchorGravity: Edges.Top | Edges.Left       // direction the float grows

    // true while the pointer is over the card (lets interactive floats stay open)
    readonly property bool cardHovered: cardHover.hovered

    default property alias content: body.data

    // ── popup ──
    readonly property Region noInputRegion: Region {}
    mask: clickThrough ? noInputRegion : null
    visible: shown
    anchor.item: target
    anchor.edges: anchorEdges
    anchor.gravity: anchorGravity

    color: "transparent"
    implicitWidth: card.implicitWidth
    implicitHeight: card.implicitHeight + gap

    Rectangle {
	id: card
        x: 0
        // gap goes on the side facing the target
        y: (float.anchorGravity & Edges.Bottom) ? float.gap : 0
        width: parent.width
        implicitWidth: Math.max(col.implicitWidth + 20, float.minWidth)
        implicitHeight: col.implicitHeight + 16
        height: implicitHeight
        radius: 0
        color: Settings.transparency ? Qt.alpha(Colors.colBg, 0.9) : Colors.colBg
        border.width: 1
        border.color: Colors.colCyan

        HoverHandler { id: cardHover }

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 10
            spacing: 4

            Text {
                visible: float.title !== ""
                Layout.fillWidth: true
                text: float.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: float.titleColor
                font.family: float.fontFamily
                font.pixelSize: float.fontSize
                font.bold: true
            }
            Rectangle {
                visible: float.title !== ""
                Layout.fillWidth: true
                height: 1
                color: Colors.colBrightBlack
            }

            ColumnLayout {
                id: body
                Layout.fillWidth: true
                spacing: 2
            }
        }
    }
}
