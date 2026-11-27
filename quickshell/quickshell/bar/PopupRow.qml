import QtQuick
import QtQuick.Layouts
import "../theme"

RowLayout {
    property string label: ""
    property string value: ""
    property color valueColor: Colors.colFg
    property int labelWidth: 52
    property int maxValueWidth: 240
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12

    Layout.fillWidth: true
    spacing: 8

    Text {
        Layout.preferredWidth: labelWidth
        text: label
        color: Colors.colBrightBlack
        font.family: fontFamily
        font.pixelSize: fontSize
    }

    Text {
        Layout.fillWidth: true
        Layout.maximumWidth: maxValueWidth
        text: value
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: valueColor
        font.family: fontFamily
        font.pixelSize: fontSize
    }
}
