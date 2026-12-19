import QtQuick
import "../theme"

Rectangle {
    id: ab

    property string text: ""
    property bool selected: false
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12
    signal clicked()

    readonly property color accent: Colors.colCyan
    readonly property color bgCol: Colors.colBg
    readonly property color fgCol: Colors.colFg

    width: lbl.implicitWidth + 16
    height: 24
    opacity: enabled ? 1 : 0.35
    color: selected ? accent : bgCol
    border.color: accent
    border.width: 1

    Text {
        id: lbl
        anchors.centerIn: parent
        text: ab.text
        color: ab.selected ? ab.bgCol : ab.fgCol
        font.family: ab.fontFamily
        font.pixelSize: ab.fontSize
        font.bold: ab.selected
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ab.clicked()
    }
}
