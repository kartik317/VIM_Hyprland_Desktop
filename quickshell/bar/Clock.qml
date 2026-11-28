import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"

MouseArea {
    id: root
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    hoverEnabled: true

    property int fontSize: 12
    property string fontFamily: "JetBrainsMono Nerd Font"

    readonly property bool hovered: root.containsMouse
    readonly property date now: clock.date

    property int monthOffset: 0
    readonly property var viewDate: new Date(now.getFullYear(), now.getMonth() + monthOffset, 1)

    onWheel: function(event) {
        root.monthOffset += event.angleDelta.y > 0 ? -1 : 1
    }
    onContainsMouseChanged: {
        if (!containsMouse) monthOffset = 0
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: Qt.formatDateTime(clock.date, "ddd dd MMM  HH:mm")
        color: Colors.colFg
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
    }
}

