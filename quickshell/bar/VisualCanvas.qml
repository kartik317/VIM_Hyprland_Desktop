import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"

PanelWindow {
    id: win

    required property var modelData
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 12
    property bool hasFocus: false
    signal exitRequested()

    screen: modelData
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; top: true; bottom: true }

    WlrLayershell.namespace: "qsdraw"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: hasFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ---- state ----
    property string tool: "pencil"   // pencil | circle | square | arrow | line | drag | select | eraser
    property int penIndex: 0
    readonly property color penColor: swatchColor(penIndex)
    property var shapes: []
    property var current: null

    // drag tool (single shape)
    property int dragIndex: -1
    // select tool
    property var selected: []        // indices into shapes
    property var marquee: null       // {x1,y1,x2,y2} while rubber-banding
    property bool selMoving: false
    // shared by drag / select-move / eraser
    property bool moved: false
    property real lastX: 0
    property real lastY: 0
    // eraser
    property bool erasedStroke: false
    readonly property real eraserRadius: 12
    property real hoverX: -1
    property real hoverY: -1

    // history (JSON snapshots of `shapes`)
    property var undoStack: []
    property var redoStack: []
    readonly property int historyMax: 100

    readonly property var tools: [
        { id: "pencil", key: "p", label: "pencil" },
        { id: "circle", key: "c", label: "circle" },
        { id: "square", key: "s", label: "square" },
        { id: "arrow",  key: "a", label: "arrow"  },
        { id: "line",   key: "l", label: "line"   },
        { id: "drag",   key: "d", label: "drag"   },
        { id: "select", key: "v", label: "select" },
        { id: "eraser", key: "e", label: "eraser" }
    ]

    function swatchColor(i) {
        var l = [Colors.colRed, Colors.colGreen, Colors.colYellow, Colors.colCyan, Colors.colFg]
        return l[i]
    }

    onHasFocusChanged: if (hasFocus) keys.forceActiveFocus()
    Component.onCompleted: if (hasFocus) keys.forceActiveFocus()
    onToolChanged: {
        selected = []
        marquee = null
        selMoving = false
        canvas.requestPaint()
    }

    // ---- history ----
    function snapshot() { return JSON.stringify(shapes) }

    // call right BEFORE changing `shapes`
    function pushUndo() {
        var u = undoStack.concat([snapshot()])
        if (u.length > historyMax) u = u.slice(u.length - historyMax)
        undoStack = u
        redoStack = []
    }

    function undo() {
        if (undoStack.length === 0) return
        var u = undoStack.slice()
        var snap = u.pop()
        undoStack = u
        redoStack = redoStack.concat([snapshot()])
        shapes = JSON.parse(snap)
        selected = []
        canvas.requestPaint()
    }

    function redo() {
        if (redoStack.length === 0) return
        var r = redoStack.slice()
        var snap = r.pop()
        redoStack = r
        undoStack = undoStack.concat([snapshot()])
        shapes = JSON.parse(snap)
        selected = []
        canvas.requestPaint()
    }

    function clearAll() {
        if (shapes.length === 0) return
        pushUndo()
        shapes = []
        selected = []
        canvas.requestPaint()
    }

    function deleteSelected() {
        if (selected.length === 0) return
        pushUndo()
        var keep = []
        for (var i = 0; i < shapes.length; i++)
            if (selected.indexOf(i) === -1) keep.push(shapes[i])
        shapes = keep
        selected = []
        canvas.requestPaint()
    }

    // ---- geometry helpers ----
    function distSeg(px, py, x1, y1, x2, y2) {
        var dx = x2 - x1, dy = y2 - y1
        var l = dx * dx + dy * dy
        var t = l === 0 ? 0 : Math.max(0, Math.min(1, ((px - x1) * dx + (py - y1) * dy) / l))
        var cx = x1 + t * dx, cy = y1 + t * dy
        return Math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy))
    }

    // used by the drag tool: circles/squares can be grabbed anywhere inside
    function hit(s, x, y) {
        var tol = 10
        if (s.type === "pencil") {
            if (s.pts.length === 1)
                return distSeg(x, y, s.pts[0].x, s.pts[0].y, s.pts[0].x, s.pts[0].y) < tol
            for (var i = 0; i < s.pts.length - 1; i++)
                if (distSeg(x, y, s.pts[i].x, s.pts[i].y, s.pts[i + 1].x, s.pts[i + 1].y) < tol) return true
            return false
        }
        if (s.type === "arrow" || s.type === "line")
            return distSeg(x, y, s.x1, s.y1, s.x2, s.y2) < tol

        return x >= Math.min(s.x1, s.x2) - tol && x <= Math.max(s.x1, s.x2) + tol
            && y >= Math.min(s.y1, s.y2) - tol && y <= Math.max(s.y1, s.y2) + tol
    }

    function moveShape(s, dx, dy) {
        if (s.type === "pencil") {
            for (var i = 0; i < s.pts.length; i++) { s.pts[i].x += dx; s.pts[i].y += dy }
        } else {
            s.x1 += dx; s.x2 += dx; s.y1 += dy; s.y2 += dy
        }
    }

    function bounds(s) {
        if (s.type === "pencil") {
            var x1 = s.pts[0].x, x2 = x1, y1 = s.pts[0].y, y2 = y1
            for (var i = 1; i < s.pts.length; i++) {
                x1 = Math.min(x1, s.pts[i].x); x2 = Math.max(x2, s.pts[i].x)
                y1 = Math.min(y1, s.pts[i].y); y2 = Math.max(y2, s.pts[i].y)
            }
            return { x1: x1, y1: y1, x2: x2, y2: y2 }
        }
        return { x1: Math.min(s.x1, s.x2), y1: Math.min(s.y1, s.y2),
                 x2: Math.max(s.x1, s.x2), y2: Math.max(s.y1, s.y2) }
    }

    // bounding box of the whole selection (null if nothing selected)
    function selBounds() {
        if (selected.length === 0) return null
        var out = null
        for (var i = 0; i < selected.length; i++) {
            var s = shapes[selected[i]]
            if (!s) continue
            var b = bounds(s)
            if (!out) out = b
            else out = { x1: Math.min(out.x1, b.x1), y1: Math.min(out.y1, b.y1),
                         x2: Math.max(out.x2, b.x2), y2: Math.max(out.y2, b.y2) }
        }
        return out
    }

    function selectInRect(m) {
        var l = Math.min(m.x1, m.x2), r = Math.max(m.x1, m.x2)
        var t = Math.min(m.y1, m.y2), b = Math.max(m.y1, m.y2)
        var out = []
        for (var i = 0; i < shapes.length; i++) {
            var sb = bounds(shapes[i])
            // select anything that overlaps the rectangle
            if (sb.x2 >= l && sb.x1 <= r && sb.y2 >= t && sb.y1 <= b) out.push(i)
        }
        selected = out
    }

    // ---- eraser (removes only the area under it) ----

    // a shape as a list of polylines (each a list of {x,y})
    function polylines(s) {
        if (s.type === "pencil") return [s.pts]
        if (s.type === "line") return [[{ x: s.x1, y: s.y1 }, { x: s.x2, y: s.y2 }]]
        if (s.type === "square") {
            var l = Math.min(s.x1, s.x2), r = Math.max(s.x1, s.x2)
            var t = Math.min(s.y1, s.y2), b = Math.max(s.y1, s.y2)
            return [[{ x: l, y: t }, { x: r, y: t }, { x: r, y: b }, { x: l, y: b }, { x: l, y: t }]]
        }
        if (s.type === "circle") {
            var cx = (s.x1 + s.x2) / 2, cy = (s.y1 + s.y2) / 2
            var rx = Math.abs(s.x2 - s.x1) / 2, ry = Math.abs(s.y2 - s.y1) / 2
            var pts = []
            for (var i = 0; i <= 90; i++) {
                var a = i / 90 * Math.PI * 2
                pts.push({ x: cx + rx * Math.cos(a), y: cy + ry * Math.sin(a) })
            }
            return [pts]
        }
        // arrow: shaft + the two head strokes
        var ang = Math.atan2(s.y2 - s.y1, s.x2 - s.x1)
        var head = 16
        return [
            [{ x: s.x1, y: s.y1 }, { x: s.x2, y: s.y2 }],
            [{ x: s.x2 - head * Math.cos(ang - 0.45), y: s.y2 - head * Math.sin(ang - 0.45) },
             { x: s.x2, y: s.y2 },
             { x: s.x2 - head * Math.cos(ang + 0.45), y: s.y2 - head * Math.sin(ang + 0.45) }]
        ]
    }

    // insert points so no two neighbours are more than `step` apart
    function densify(pts, step) {
        var out = [{ x: pts[0].x, y: pts[0].y }]
        for (var i = 1; i < pts.length; i++) {
            var a = pts[i - 1], b = pts[i]
            var d = Math.sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y))
            var n = Math.max(1, Math.ceil(d / step))
            for (var k = 1; k <= n; k++)
                out.push({ x: a.x + (b.x - a.x) * k / n, y: a.y + (b.y - a.y) * k / n })
        }
        return out
    }

    function eraseAt(x, y) {
        var r = eraserRadius, r2 = r * r
        var out = []
        var changed = false

        for (var i = 0; i < shapes.length; i++) {
            var s = shapes[i]
            var b = bounds(s)
            if (b.x2 < x - r - 2 || b.x1 > x + r + 2 || b.y2 < y - r - 2 || b.y1 > y + r + 2) {
                out.push(s)
                continue
            }

            var lines = polylines(s)
            var pieces = []
            var touched = false
            for (var li = 0; li < lines.length; li++) {
                var dense = densify(lines[li], 3)
                var cur = []
                for (var p = 0; p < dense.length; p++) {
                    var dx = dense[p].x - x, dy = dense[p].y - y
                    if (dx * dx + dy * dy < r2) {
                        touched = true
                        if (cur.length >= 2) pieces.push(cur)
                        cur = []
                    } else {
                        cur.push(dense[p])
                    }
                }
                if (cur.length >= 2) pieces.push(cur)
            }

            if (!touched) { out.push(s); continue }

            changed = true
            for (var q = 0; q < pieces.length; q++)
                out.push({ type: "pencil", color: s.color, pts: pieces[q] })
        }

        if (!changed) return
        if (!erasedStroke) { pushUndo(); erasedStroke = true }
        shapes = out
        selected = []
        canvas.requestPaint()
    }

    // erase along a line so fast mouse movement doesn't skip gaps
    function eraseSegment(x1, y1, x2, y2) {
        var d = Math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1))
        var n = Math.max(1, Math.ceil(d / (eraserRadius / 2)))
        for (var k = 1; k <= n; k++)
            eraseAt(x1 + (x2 - x1) * k / n, y1 + (y2 - y1) * k / n)
    }

    function drawShape(ctx, s) {
        ctx.strokeStyle = s.color
        ctx.lineWidth = 3
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.beginPath()

        if (s.type === "pencil") {
            ctx.moveTo(s.pts[0].x, s.pts[0].y)
            if (s.pts.length === 1) ctx.lineTo(s.pts[0].x + 0.1, s.pts[0].y)
            for (var i = 1; i < s.pts.length; i++) ctx.lineTo(s.pts[i].x, s.pts[i].y)
        } else if (s.type === "square") {
            ctx.rect(Math.min(s.x1, s.x2), Math.min(s.y1, s.y2),
                     Math.abs(s.x2 - s.x1), Math.abs(s.y2 - s.y1))
        } else if (s.type === "circle") {
            var cx = (s.x1 + s.x2) / 2, cy = (s.y1 + s.y2) / 2
            var rx = Math.abs(s.x2 - s.x1) / 2, ry = Math.abs(s.y2 - s.y1) / 2
            ctx.save()
            ctx.translate(cx, cy)
            ctx.scale(Math.max(rx, 0.01), Math.max(ry, 0.01))
            ctx.arc(0, 0, 1, 0, Math.PI * 2)
            ctx.restore()
        } else if (s.type === "line") {
            ctx.moveTo(s.x1, s.y1)
            ctx.lineTo(s.x2, s.y2)
        } else if (s.type === "arrow") {
            var ang = Math.atan2(s.y2 - s.y1, s.x2 - s.x1)
            var head = 16
            ctx.moveTo(s.x1, s.y1)
            ctx.lineTo(s.x2, s.y2)
            ctx.moveTo(s.x2 - head * Math.cos(ang - 0.45), s.y2 - head * Math.sin(ang - 0.45))
            ctx.lineTo(s.x2, s.y2)
            ctx.lineTo(s.x2 - head * Math.cos(ang + 0.45), s.y2 - head * Math.sin(ang + 0.45))
        }
        ctx.stroke()
    }

    // ---- canvas ----
    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            for (var i = 0; i < win.shapes.length; i++) win.drawShape(ctx, win.shapes[i])
            if (win.current) win.drawShape(ctx, win.current)

            // selection overlay: translucent rubber band + translucent box around selection
            ctx.save()
            ctx.lineWidth = 1
            ctx.setLineDash([5, 4])

            if (win.marquee) {
                var m = win.marquee
                var mx = Math.min(m.x1, m.x2), my = Math.min(m.y1, m.y2)
                var mw = Math.abs(m.x2 - m.x1), mh = Math.abs(m.y2 - m.y1)
                ctx.fillStyle = Qt.alpha(Colors.colFg, 0.15)
                ctx.strokeStyle = Qt.alpha(Colors.colFg, 0.8)
                ctx.fillRect(mx, my, mw, mh)
                ctx.strokeRect(mx, my, mw, mh)
            }

            var b = win.selBounds()
            if (b) {
                var pad = 6
                ctx.fillStyle = Qt.alpha(Colors.colFg, 0.10)
                ctx.strokeStyle = Qt.alpha(Colors.colFg, 0.7)
                ctx.fillRect(b.x1 - pad, b.y1 - pad, (b.x2 - b.x1) + pad * 2, (b.y2 - b.y1) + pad * 2)
                ctx.strokeRect(b.x1 - pad, b.y1 - pad, (b.x2 - b.x1) + pad * 2, (b.y2 - b.y1) + pad * 2)
            }
            ctx.restore()
        }
    }

    // ---- keyboard ----
    Item {
        id: keys
        focus: true
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                win.exitRequested()
                event.accepted = true
                return
            }

            // Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_Z) {
                    if (event.modifiers & Qt.ShiftModifier) win.redo()
                    else win.undo()
                    event.accepted = true
                } else if (event.key === Qt.Key_Y) {
                    win.redo()
                    event.accepted = true
                }
                return
            }
            if (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)) return

            if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                win.deleteSelected()
                event.accepted = true
                return
            }

            var k = event.text.toLowerCase()
            for (var i = 0; i < win.tools.length; i++) {
                if (win.tools[i].key === k) { win.tool = win.tools[i].id; event.accepted = true; return }
            }
            if (k === "u") {                       // undo
                win.undo()
                event.accepted = true
            } else if (k === "r") {                // redo
                win.redo()
                event.accepted = true
            } else if (k === "x") {                // clear all
                win.clearAll()
                event.accepted = true
            } else if (k >= "1" && k <= "5") {     // colour
                win.penIndex = Number(k) - 1
                event.accepted = true
            }
        }
    }

    // ---- mouse ----
    MouseArea {
        id: ma
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        cursorShape: {
            if (win.tool === "drag") return Qt.OpenHandCursor
            if (win.tool === "select") return win.selMoving ? Qt.SizeAllCursor : Qt.CrossCursor
            if (win.tool === "eraser") return Qt.BlankCursor
            return Qt.CrossCursor
        }

        onExited: { win.hoverX = -1; win.hoverY = -1 }

        onPressed: function(m) {
            keys.forceActiveFocus()
            win.lastX = m.x
            win.lastY = m.y
            win.moved = false

            if (win.tool === "drag") {
                win.dragIndex = -1
                for (var i = win.shapes.length - 1; i >= 0; i--) {   // topmost first
                    if (win.hit(win.shapes[i], m.x, m.y)) { win.dragIndex = i; break }
                }
                return
            }

            if (win.tool === "select") {
                var b = win.selBounds()
                var pad = 10
                if (b && m.x >= b.x1 - pad && m.x <= b.x2 + pad && m.y >= b.y1 - pad && m.y <= b.y2 + pad) {
                    win.selMoving = true          // press inside the selection: move it
                } else {
                    win.selected = []             // press outside: start a new rubber band
                    win.marquee = { x1: m.x, y1: m.y, x2: m.x, y2: m.y }
                }
                canvas.requestPaint()
                return
            }

            if (win.tool === "eraser") {
                win.erasedStroke = false
                win.eraseAt(m.x, m.y)
                return
            }

            if (win.tool === "pencil")
                win.current = { type: "pencil", color: win.penColor.toString(), pts: [{ x: m.x, y: m.y }] }
            else
                win.current = { type: win.tool, color: win.penColor.toString(), x1: m.x, y1: m.y, x2: m.x, y2: m.y }
            canvas.requestPaint()
        }

        onPositionChanged: function(m) {
            win.hoverX = m.x
            win.hoverY = m.y
            if (!ma.pressed) return

            if (win.tool === "drag") {
                if (win.dragIndex < 0) return
                if (!win.moved) { win.pushUndo(); win.moved = true }
                win.moveShape(win.shapes[win.dragIndex], m.x - win.lastX, m.y - win.lastY)
                win.lastX = m.x
                win.lastY = m.y
                canvas.requestPaint()
                return
            }

            if (win.tool === "select") {
                if (win.selMoving) {
                    if (!win.moved) { win.pushUndo(); win.moved = true }
                    var dx = m.x - win.lastX, dy = m.y - win.lastY
                    for (var i = 0; i < win.selected.length; i++)
                        win.moveShape(win.shapes[win.selected[i]], dx, dy)
                    win.lastX = m.x
                    win.lastY = m.y
                } else if (win.marquee) {
                    win.marquee = { x1: win.marquee.x1, y1: win.marquee.y1, x2: m.x, y2: m.y }
                }
                canvas.requestPaint()
                return
            }

            if (win.tool === "eraser") {
                win.eraseSegment(win.lastX, win.lastY, m.x, m.y)
                win.lastX = m.x
                win.lastY = m.y
                return
            }

            if (!win.current) return
            if (win.current.type === "pencil") {
                win.current.pts.push({ x: m.x, y: m.y })
            } else {
                win.current.x2 = m.x
                win.current.y2 = m.y
            }
            canvas.requestPaint()
        }

        onReleased: {
            if (win.tool === "drag") { win.dragIndex = -1; return }

            if (win.tool === "select") {
                if (win.selMoving) {
                    win.selMoving = false
                } else if (win.marquee) {
                    win.selectInRect(win.marquee)
                    win.marquee = null
                }
                canvas.requestPaint()
                return
            }

            if (win.tool === "eraser") return

            if (!win.current) return
            var s = win.current
            win.current = null
            var tiny = s.type !== "pencil" && Math.abs(s.x2 - s.x1) < 3 && Math.abs(s.y2 - s.y1) < 3
            if (!tiny) {
                win.pushUndo()
                win.shapes = win.shapes.concat([s])
            }
            canvas.requestPaint()
        }
    }

    // eraser size indicator (follows the mouse)
    Rectangle {
        visible: win.tool === "eraser" && win.hoverX >= 0
        x: win.hoverX - win.eraserRadius
        y: win.hoverY - win.eraserRadius
        width: win.eraserRadius * 2
        height: win.eraserRadius * 2
        radius: win.eraserRadius
        color: Qt.alpha(Colors.colFg, 0.12)
        border.color: Colors.colFg
        border.width: 1
    }

    // ---- toolbar (bottom left, above the bar) ----
    Column {
        id: toolbar
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 8
        anchors.bottomMargin: 40
        spacing: 4

        // tools
        Row {
            spacing: 4
            Repeater {
                model: win.tools
                delegate: DrawButton {
                    required property var modelData
                    fontFamily: win.fontFamily
                    fontSize: win.fontSize
                    text: modelData.key + " " + modelData.label
                    selected: win.tool === modelData.id
                    onClicked: win.tool = modelData.id
                }
            }
        }

        // history + colours
        Row {
            spacing: 4

            DrawButton {
                fontFamily: win.fontFamily
                fontSize: win.fontSize
                text: "u undo"
                enabled: win.undoStack.length > 0
                onClicked: win.undo()
            }
            DrawButton {
                fontFamily: win.fontFamily
                fontSize: win.fontSize
                text: "r redo"
                enabled: win.redoStack.length > 0
                onClicked: win.redo()
            }
            DrawButton {
                fontFamily: win.fontFamily
                fontSize: win.fontSize
                text: "x clear"
                enabled: win.shapes.length > 0
                onClicked: win.clearAll()
            }

            // colour swatches (keys 1-5)
            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    width: 24
                    height: 24
                    color: win.swatchColor(index)
                    border.color: win.penIndex === index ? Colors.colFg : Colors.colBg
                    border.width: 2
                    MouseArea {
                        anchors.fill: parent
                        onClicked: win.penIndex = index
                    }
                }
            }
        }
    }
}
