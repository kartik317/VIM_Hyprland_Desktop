import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../theme"

// Keyboard-driven tray, used by Tray.qml.
// h/l move, Enter activate, j open menu, k back, Esc/q close
Item {
    id: strip

    property bool open: false
    property string fontFamily
    property int fontSize
    property real maxWidth: 600
    signal closeRequested()


    property var app: null          // tray item whose menu is showing
    property var sub: null          // submenu entry
    property int index: 0
    property int appIndex: 0
    property int menuIndex: 0

    readonly property var apps: SystemTray.items.values
    readonly property var entries: sub
        ? subOpener.children.values.filter(function(e) { return !e.isSeparator })
        : (app ? menuOpener.children.values.filter(function(e) { return !e.isSeparator }) : [])
    readonly property var list: app ? entries : apps

    visible: open
    implicitWidth: view.width

    QsMenuOpener { id: menuOpener; menu: strip.app ? strip.app.menu : null }
    QsMenuOpener { id: subOpener; menu: strip.sub }

    onOpenChanged: {
        sub = null
        app = null
        index = 0
        if (open) Qt.callLater(function() { strip.forceActiveFocus() })
    }

    onListChanged: index = Math.max(0, Math.min(index, list.length - 1))

    // the app whose menu is open may quit
    onAppsChanged: {
        if (app && apps.indexOf(app) === -1) {
            sub = null
            app = null
            index = 0
        }
    }

    function move(step) {
        var n = list.length
        if (n > 0) index = (index + step + n) % n
    }

    function openMenu() {
        var cur = list[index]
        if (!cur) return
        if (!app) {
            if (!cur.hasMenu) return
            appIndex = index
            app = cur
            index = 0
        } else if (!sub && cur.hasChildren && cur.enabled) {
            menuIndex = index
            sub = cur
            index = 0
        }
    }

    function back() {
        if (sub) {
            sub = null
            index = menuIndex
        } else if (app) {
            app = null
            index = appIndex
        } else {
            closeRequested()
        }
    }

    function accept() {
        var cur = list[index]
        if (!cur) return
        if (!app) {
            if (cur.onlyMenu) { openMenu(); return }
            closeRequested()            // release the keyboard first
            Qt.callLater(function() { cur.activate() })
        } else {
            if (!cur.enabled) return
            if (cur.hasChildren) { openMenu(); return }
            cur.triggered()
            closeRequested()
        }
    }

    Keys.onPressed: function(event) {
        var k = event.key
        if (k === Qt.Key_H || k === Qt.Key_Left) move(-1)
        else if (k === Qt.Key_L || k === Qt.Key_Right) move(1)
        else if (k === Qt.Key_J || k === Qt.Key_Down) openMenu()
        else if (k === Qt.Key_K || k === Qt.Key_Up) back()
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) accept()
        else if (k === Qt.Key_Escape || k === Qt.Key_Q) closeRequested()
        else return
        event.accepted = true
    }

    Item {
        id: view
        width: Math.min(row.implicitWidth, strip.maxWidth)
        height: parent.height
        clip: true

        Row {
            id: row
            height: parent.height

            // keep the selected entry in view when the list is too wide
            readonly property Item current: rep.count > strip.index ? rep.itemAt(strip.index) : null
            x: current && width > view.width
                ? -Math.max(0, Math.min(width - view.width, current.x + current.width / 2 - view.width / 2))
                : 0

            Text {
                visible: strip.list.length === 0
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: strip.app ? "(empty menu)" : "(tray is empty)"
                color: Colors.colBrightBlack
                font.family: strip.fontFamily
                font.pixelSize: strip.fontSize
            }

            Repeater {
                id: rep
                model: strip.list

                Rectangle {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === strip.index
                    readonly property color fg: selected ? Colors.colBg
                        : (strip.app && !modelData.enabled ? Colors.colBrightBlack : Colors.colFg)

                    height: row.height
                    width: content.implicitWidth + 12
                    radius: 0
                    color: selected ? Colors.colCyan : "transparent"

                    Row {
                        id: content
                        anchors.centerIn: parent
                        spacing: 6

                        IconImage {
                            visible: !strip.app
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 14
                            source: strip.app ? "" : (cell.modelData.icon || "")
                        }

                        // app names only show for the selected icon
                        Text {
                            visible: strip.app !== null || cell.selected
                            anchors.verticalCenter: parent.verticalCenter
                            textFormat: Text.PlainText
                            text: {
                                var m = cell.modelData
                                if (!strip.app) return m.tooltipTitle || m.title || m.id || ""
                                var check = m.checkState === Qt.Checked ? "[x] " : ""
                                return check + (m.text || "") + (m.hasChildren ? " >" : "")
                            }
                            color: cell.fg
                            font.family: strip.fontFamily
                            font.pixelSize: strip.fontSize
                            font.bold: cell.selected
                        }
                    }
                }
            }
        }
    }
}

