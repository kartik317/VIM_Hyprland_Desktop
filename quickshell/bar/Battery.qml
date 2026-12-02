import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../theme"

Rectangle {
    id: batteryRoot

    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12

    readonly property var bat: UPower.displayDevice
    readonly property int percent: bat ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: bat
        && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged)
    readonly property bool low: percent <= 15 && !charging

    visible: bat && bat.isPresent
    Layout.fillHeight: true
    Layout.preferredWidth: visible ? 62 : 0
    Layout.minimumWidth: visible ? 62 : 0
    Layout.maximumWidth: visible ? 62 : 0
    implicitWidth: visible ? 62 : 0
    color: low ? Colors.colRed : Colors.colCyan

    Text {
        anchors.centerIn: parent
        text: (batteryRoot.charging ? "+" : "") + batteryRoot.percent + "%"
        color: Colors.colBg
        font.family: batteryRoot.fontFamily
        font.pixelSize: batteryRoot.fontSize
        font.bold: true
    }
}
