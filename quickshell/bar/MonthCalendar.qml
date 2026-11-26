import QtQuick
import QtQuick.Layouts
import "../theme"

// Month grid (always 6 rows, so the popup never changes height).
//   MonthCalendar { year: 2026; month: 10; today: new Date() }   // month is 0-11
ColumnLayout {
    id: cal

    property int year: new Date().getFullYear()
    property int month: new Date().getMonth()
    property var today: new Date()
    property int firstDay: 1            // 0 = Sunday first, 1 = Monday first
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12
    property int cellW: 26
    property int cellH: 18

    spacing: 2

    readonly property var dayNames: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
    // how many days of the previous month show before the 1st
    readonly property int lead: (new Date(year, month, 1).getDay() - firstDay + 7) % 7

    // weekday header
    GridLayout {
        columns: 7
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: 7
            delegate: Text {
                required property int index
                Layout.preferredWidth: cal.cellW
                horizontalAlignment: Text.AlignHCenter
                text: cal.dayNames[(cal.firstDay + index) % 7]
                color: Colors.colCyan
                font.family: cal.fontFamily
                font.pixelSize: cal.fontSize
                font.bold: true
            }
        }
    }

    // day cells
    GridLayout {
        columns: 7
        columnSpacing: 0
        rowSpacing: 0

        Repeater {
            model: 42
            delegate: Rectangle {
                id: cell
                required property int index
                readonly property var d: new Date(cal.year, cal.month, 1 - cal.lead + index)
                readonly property bool inMonth: d.getMonth() === cal.month
                readonly property bool isToday: d.getFullYear() === cal.today.getFullYear()
                    && d.getMonth() === cal.today.getMonth()
                    && d.getDate() === cal.today.getDate()

                Layout.preferredWidth: cal.cellW
                Layout.preferredHeight: cal.cellH
                radius: 0
                color: isToday ? Colors.colCyan : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: cell.d.getDate()
                    color: cell.isToday ? Colors.colBg
                         : cell.inMonth ? Colors.colFg
                         : Colors.colBrightBlack
                    font.family: cal.fontFamily
                    font.pixelSize: cal.fontSize
                    font.bold: cell.isToday
                }
            }
        }
    }
}

