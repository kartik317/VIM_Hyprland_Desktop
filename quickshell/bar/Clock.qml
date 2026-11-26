import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"

// Clock label that reports hover and can page through months with the scroll wheel.
// Set the right margin where you place it:  Clock { Layout.rightMargin: 12 }
MouseArea {
    id: root
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    hoverEnabled: true

    property int fontSize: 12
    property string fontFamily: "JetBrainsMono Nerd Font"

    readonly property bool hovered: root.containsMouse
    readonly property date now: clock.date

    // scroll over the clock to move the calendar: wheel up = previous month, down = next
    property int monthOffset: 0
    readonly property var viewDate: new Date(now.getFullYear(), now.getMonth() + monthOffset, 1)

    onWheel: function(event) {
        root.monthOffset += event.angleDelta.y > 0 ? -1 : 1
    }
    // jump back to the current month whenever the popup closes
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

