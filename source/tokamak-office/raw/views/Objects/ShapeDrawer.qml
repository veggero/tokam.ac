// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// Draws a shape of ShapeIndex over the document: by dragging, by clicks for a
// curve and a polygon (a double-click or Return ends it). A click alone, or
// putInMiddle(), makes one of the usual size. Shift keeps the proportions and
// lines at steps of 45°, Ctrl draws from the middle, Escape gives up.
Item {
    id: drawer

    property Item view: Office.Editing.view
    property Office.OfficeDocument document: Office.Editing.document
    // The shape being drawn, of ShapeIndex, or null.
    property var shape: null
    readonly property string kind: drawer.shape?.kind ?? ""
    readonly property bool byPoints: drawer.kind === "curve" || drawer.kind === "polygon"
    readonly property bool isLine: ["line", "measure", "connector"].includes(drawer.kind)
    // A circle and a square stay one, unless Shift is held.
    readonly property bool isRegular: /^BasicShapes\.(quadrat|round-quadrat|circle|circle-pie|ring)$/.test(drawer.shape?.command ?? "")
    signal drawn()

    parent: drawer.view
    anchors.fill: parent
    visible: !!drawer.shape
    z: 1

    // Points of the document, in twips.
    property var points: []
    // A copy: a property's own point changes with it.
    function addPoint(p) { drawer.points = [...drawer.points, Qt.point(p.x, p.y)] }
    property point from
    property point to
    property bool dragging: false
    property bool fromMiddle: false
    // The click it was picked with: a second one there is a double-click, though its popover is gone.
    property double pickedAt: 0
    property point pickedOn
    // Where a connector can hold to: [{ x, y, width, height }] in twips.
    property var places: []

    // `on` is where on the screen it was clicked: the popover is a window of its own.
    function start(shape, on) {
        drawer.points = []
        drawer.dragging = false
        drawer.places = []
        drawer.shape = shape
        drawer.pickedAt = on ? Date.now() : 0
        drawer.pickedOn = on ?? Qt.point(0, 0)
        drawer.forceActiveFocus(Qt.OtherFocusReason)
        if (shape.kind === "connector") drawer.document.call("objects.places", {}, (places) => { if (drawer.kind === "connector") drawer.places = places ?? [] })
    }
    function stop() {
        drawer.shape = null
        drawer.view?.forceActiveFocus(Qt.OtherFocusReason)
    }

    // The usual size, around a point of the document.
    function putAround(shape, at) {
        const area = drawer.document.kind === Office.OfficeDocument.Presentation ? drawer.document.size : Qt.size(13600, 10200)
        const most = Math.min(area.width, area.height)
        if (shape.kind === "line" || shape.kind === "measure" || shape.kind === "connector") {
            const half = most * 0.2
            return drawer.make(shape, Qt.point(at.x - half, at.y), Qt.point(at.x + half, at.y), [], true)
        }
        const root = Math.sqrt(shape.aspect ?? (shape.kind === "arc" || shape.kind === "solid" ? 1 : 1.5))
        const width = most * 0.34 * root, height = most * 0.34 / root
        const corner = Qt.point(at.x - width / 2, at.y - height / 2)
        // What its icon shows, for what has no form until it is drawn.
        const forms = {
            curve: [[0, 0.8], [0.35, 0.1], [0.65, 0.9], [1, 0.2]], polygon: [[0, 1], [0.25, 0], [0.6, 0.7], [1, 0]], freehand: [[0, 0.7], [0.2, 0.1], [0.4, 0.8], [0.6, 0.3], [0.8, 0.8], [1, 0.5]]
        }
        const closedForm = [[0, 0.9], [0.2, 0.1], [0.55, 0.3], [1, 0], [0.9, 1]]
        const form = shape.closed ? closedForm : forms[shape.kind] ?? []
        drawer.make(shape, corner, Qt.point(corner.x + width, corner.y + height), form.map(p => Qt.point(corner.x + p[0] * width, corner.y + p[1] * height)))
    }
    function putInMiddle(shape) {
        const slide = drawer.document.kind === Office.OfficeDocument.Presentation && drawer.view.fit === Office.DocumentView.FitPage
        drawer.putAround(shape, slide ? Qt.point(drawer.document.size.width / 2, drawer.document.size.height / 2)
                                      : drawer.view.toDocument(Qt.point(drawer.view.width / 2, drawer.view.height / 2)))
    }

    // ---- lines through points

    // Leaves out the points a line passes near enough without.
    function thinned(points, near) {
        if (points.length < 3) return points
        const a = points[0], b = points[points.length - 1], length = Math.hypot(b.x - a.x, b.y - a.y)
        let furthest = 0, at = 0
        for (let i = 1; i < points.length - 1; ++i) {
            const p = points[i]
            const off = length > 0 ? Math.abs((b.x - a.x) * (a.y - p.y) - (a.x - p.x) * (b.y - a.y)) / length : Math.hypot(p.x - a.x, p.y - a.y)
            if (off > furthest) { furthest = off; at = i }
        }
        if (furthest <= near) return [a, b]
        return [...drawer.thinned(points.slice(0, at + 1), near).slice(0, -1), ...drawer.thinned(points.slice(at), near)]
    }
    // A smooth curve through them: points with { control: true } between, as LibreOffice's.
    function smooth(points, closed) {
        const count = points.length
        if (count < 3) return points
        const at = (i) => closed ? points[(i + count) % count] : points[Math.max(0, Math.min(count - 1, i))]
        const out = [points[0]]
        for (let i = 0; i < (closed ? count : count - 1); ++i) {
            const [before, a, b, after] = [at(i - 1), at(i), at(i + 1), at(i + 2)]
            out.push({ x: a.x + (b.x - before.x) / 6, y: a.y + (b.y - before.y) / 6, control: true },
                     { x: b.x - (after.x - a.x) / 6, y: b.y - (after.y - a.y) / 6, control: true }, b)
        }
        return out
    }
    function through(points, kind, closed) {
        if (kind === "polygon") return closed && points.length ? [...points, points[0]] : points
        return drawer.smooth(kind === "freehand" ? drawer.thinned(points, 2 / drawer.view.scale()) : points, closed)
    }
    // The curve as many short lines, for a tool that follows the pointer.
    function traced(curve) {
        const out = [curve[0]]
        for (let i = 1; i < curve.length;) {
            if (!curve[i].control) { out.push(curve[i++]); continue }
            const a = curve[i - 1], [b, c, d] = curve.slice(i, i + 3)
            for (let t = 1; t <= 12; ++t) {
                const u = t / 12, v = 1 - u
                out.push({ x: v * v * v * a.x + 3 * v * v * u * b.x + 3 * v * u * u * c.x + u * u * u * d.x, y: v * v * v * a.y + 3 * v * v * u * b.y + 3 * v * u * u * c.y + u * u * u * d.y })
            }
            i += 3
        }
        return out
    }

    // ---- making it

    function make(shape, from, to, points, loose) {
        const slides = drawer.document.kind === Office.OfficeDocument.Presentation
        const plain = (p) => Qt.point(Math.round(p.x), Math.round(p.y))
        const curve = points.length ? drawer.through(points, shape.kind, shape.closed) : []
        const drawnOn = ["curve", "polygon", "freehand"].includes(shape.kind)
        if (shape.kind === "solid" || (shape.kind === "arc" && !slides) || (drawnOn && !slides)) {
            // Its own tools, as the pointer would use them.
            const middle = Qt.point((from.x + to.x) / 2, (from.y + to.y) / 2)
            const use = (command, strokes, twice) => drawer.document.call("objects.take", { command: command }, () => {
                drawer.view.draw(strokes, twice ?? false)
                drawer.document.call("objects.putAway", {})
            })
            if (shape.kind === "solid") use(shape.command, [[plain(from), plain(middle), plain(to)]])
            else if (shape.kind === "arc") {
                // The box, then where the arc starts and where it ends.
                const half = Qt.point((to.x - from.x) / 2, (to.y - from.y) / 2)
                const ends = shape.command === "Arc" ? [[half.x, 0], [-half.x, 0]] : [[-half.x * 0.7, half.y * 0.7], [half.x * 0.7, -half.y * 0.7]]
                use(shape.command, [[plain(from), plain(middle), plain(to)], ...ends.map(e => [plain(Qt.point(middle.x + e[0], middle.y + e[1]))])])
            } else if (shape.kind === "polygon") {
                // The first line is dragged, the others are clicked.
                use(shape.command, [points.slice(0, 2).map(plain), ...points.slice(2).map(p => [plain(p)]), [plain(points[points.length - 1])]], true)
            } else use(shape.closed ? "Freeline" : "Freeline_Unfilled", [drawer.traced(curve).map(plain)])
        } else {
            drawer.view.centreNextOn(plain(Qt.point((from.x + to.x) / 2, (from.y + to.y) / 2)))
            drawer.document.call("objects.draw", {
                command: shape.command, kind: shape.kind, title: Office.CommandCatalog.label(shape.command, drawer.document.kind),
                from: { x: from.x, y: from.y }, to: { x: to.x, y: to.y }, loose: loose ?? false, points: curve.map(p => ({ x: p.x, y: p.y, control: !!p.control }))
            })
        }
        drawer.stop()
        drawer.drawn()
    }
    function finish() {
        if (drawer.byPoints) {
            if (drawer.points.length < (drawer.shape.closed ? 3 : 2)) return drawer.stop()
            return drawer.make(drawer.shape, drawer.points[0], drawer.points[drawer.points.length - 1], drawer.points)
        }
        const [a, b] = drawer.corners()
        const small = 4 / drawer.view.scale()
        if (drawer.kind === "freehand") return drawer.points.length > 2 ? drawer.make(drawer.shape, drawer.from, drawer.to, drawer.points) : drawer.stop()
        if (Math.abs(b.x - a.x) < small && Math.abs(b.y - a.y) < small) return drawer.putAround(drawer.shape, drawer.from)
        if (drawer.isLine) return drawer.make(drawer.shape, a, b, [])
        drawer.make(drawer.shape, Qt.point(Math.min(a.x, b.x), Math.min(a.y, b.y)), Qt.point(Math.max(a.x, b.x), Math.max(a.y, b.y)), [])
    }

    // `to` as the keys held want it.
    function held(from, to, modifiers) {
        if (((modifiers & Qt.ShiftModifier) !== 0) === drawer.isRegular) return to
        const x = to.x - from.x, y = to.y - from.y
        if (drawer.isLine || drawer.byPoints) {
            const angle = Math.round(Math.atan2(y, x) / (Math.PI / 4)) * Math.PI / 4, length = x * Math.cos(angle) + y * Math.sin(angle)
            return Qt.point(from.x + length * Math.cos(angle), from.y + length * Math.sin(angle))
        }
        const aspect = drawer.shape.aspect ?? 1, tall = Math.max(Math.abs(x) / aspect, Math.abs(y))
        return Qt.point(from.x + Math.sign(x) * tall * aspect, from.y + Math.sign(y) * tall)
    }
    function corners() {
        return drawer.fromMiddle ? [Qt.point(2 * drawer.from.x - drawer.to.x, 2 * drawer.from.y - drawer.to.y), drawer.to] : [drawer.from, drawer.to]
    }

    Keys.onEscapePressed: drawer.stop()
    Keys.onReturnPressed: drawer.byPoints && drawer.points.length ? drawer.finish() : drawer.putInMiddle(drawer.shape)
    Keys.onEnterPressed: drawer.byPoints && drawer.points.length ? drawer.finish() : drawer.putInMiddle(drawer.shape)
    Keys.onPressed: (event) => {
        if (event.key !== Qt.Key_Backspace || !drawer.byPoints || drawer.points.length < 2) return
        drawer.points = drawer.points.slice(0, -1)
        event.accepted = true
    }
    // Something else took the keys: a menu, another document.
    property bool keepsKeys: true
    onActiveFocusChanged: if (!drawer.activeFocus && drawer.keepsKeys && !drawer.dragging) drawer.shape = null

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: true
        property point at
        function moved(mouse) {
            pointer.at = Qt.point(mouse.x, mouse.y)
            const here = drawer.view.toDocument(pointer.at)
            drawer.fromMiddle = (mouse.modifiers & Qt.ControlModifier) !== 0 && drawer.dragging
            const start = drawer.byPoints ? drawer.points[drawer.points.length - 1] : drawer.from
            drawer.to = start ? drawer.held(start, here, mouse.modifiers) : here
            if (drawer.dragging && drawer.kind === "freehand") {
                const last = drawer.points[drawer.points.length - 1]
                if (Math.hypot(here.x - last.x, here.y - last.y) * drawer.view.scale() >= 2) drawer.addPoint(here)
            }
        }
        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) return drawer.byPoints && drawer.points.length > 1 ? drawer.finish() : drawer.stop()
            const pressed = drawer.mapToGlobal(mouse.x, mouse.y), near = Qt.styleHints.startDragDistance
            // With time to spare: between them the popover closes.
            if (Date.now() - drawer.pickedAt < Qt.styleHints.mouseDoubleClickInterval * 3 && Math.abs(pressed.x - drawer.pickedOn.x) < near && Math.abs(pressed.y - drawer.pickedOn.y) < near)
                return drawer.putInMiddle(drawer.shape)
            const here = drawer.view.toDocument(Qt.point(mouse.x, mouse.y))
            if (drawer.byPoints) {
                pointer.moved(mouse)
                drawer.addPoint(drawer.points.length ? drawer.to : here)
                return
            }
            drawer.from = drawer.to = here
            drawer.points = [here]
            drawer.dragging = true
        }
        onPositionChanged: (mouse) => pointer.moved(mouse)
        onReleased: (mouse) => {
            if (!drawer.shape) return
            if (drawer.byPoints) {
                // A drag gives a line its two ends at once.
                const last = drawer.points[drawer.points.length - 1]
                if (last && Math.hypot(drawer.to.x - last.x, drawer.to.y - last.y) * drawer.view.scale() > Qt.styleHints.startDragDistance) drawer.addPoint(drawer.to)
                return
            }
            if (!drawer.dragging) return
            drawer.dragging = false
            drawer.finish()
        }
        onDoubleClicked: if (drawer.byPoints && drawer.points.length > 1) drawer.finish()
        onCanceled: drawer.dragging = false

        // Past an edge the document goes on under the pointer.
        Timer {
            interval: 16
            repeat: true
            running: drawer.dragging
            onTriggered: {
                const x = Math.min(0, pointer.at.x) + Math.max(0, pointer.at.x - drawer.width), y = Math.min(0, pointer.at.y) + Math.max(0, pointer.at.y - drawer.height)
                if (x || y) drawer.view.scrollBy(x / 4, y / 4, false)
            }
        }
    }

    // ---- what it will be

    // Where things are now, however the document is scrolled and zoomed.
    readonly property var placed: [drawer.view?.scrollX, drawer.view?.scrollY, drawer.view?.zoom, drawer.width]
    function inView(p) {
        const at = drawer.view.toView(Qt.rect(Math.round(p.x), Math.round(p.y), 1, 1))
        return Qt.point(at.x, at.y)
    }
    readonly property string sketch: {
        drawer.placed
        if (!drawer.shape) return ""
        if (drawer.byPoints || drawer.kind === "freehand") {
            if (!drawer.points.length) return ""
            const points = drawer.byPoints ? [...drawer.points, drawer.to] : drawer.points
            const line = drawer.kind === "freehand" ? points : drawer.through(points, drawer.kind, drawer.shape.closed && points.length > 2)
            let out = ""
            line.map(drawer.inView).forEach((p, i) => out += (i === 0 ? "M" : !line[i].control ? (line[i - 1].control ? " " : "L") : line[i - 1].control ? " " : "C") + p.x + " " + p.y)
            return out
        }
        if (!drawer.dragging) return ""
        const [a, b] = drawer.corners().map(drawer.inView)
        if (drawer.isLine) return `M${a.x} ${a.y}L${b.x} ${b.y}`
        const x = Math.min(a.x, b.x), y = Math.min(a.y, b.y), width = Math.abs(b.x - a.x), height = Math.abs(b.y - a.y)
        if (!drawer.shape.outline) return `M${x} ${y}h${width}v${height}h${-width}Z`
        let horizontal = true
        return drawer.shape.outline.replace(/-?\d+/g, (value) => {
            const at = horizontal ? x + value * width / 1000 : y + value * height / 1000
            horizontal = !horizontal
            return at.toFixed(1)
        })
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Kirigami.Theme.highlightColor
            strokeWidth: 1.5
            fillColor: drawer.shape?.closed || drawer.shape?.outline ? Qt.alpha(Kirigami.Theme.highlightColor, 0.15) : "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathSvg { path: drawer.sketch }
        }
    }
    // The sides of the shape a connector is over.
    Repeater {
        model: {
            drawer.placed
            const at = drawer.to
            if (drawer.kind !== "connector" || !at) return []
            const near = 6 / drawer.view.scale()
            const over = drawer.places.slice().reverse().find(p => at.x >= p.x - near && at.y >= p.y - near && at.x <= p.x + p.width + near && at.y <= p.y + p.height + near)
            if (!over) return []
            return [[0.5, 0], [1, 0.5], [0.5, 1], [0, 0.5]].map(s => drawer.inView(Qt.point(over.x + over.width * s[0], over.y + over.height * s[1])))
        }
        Rectangle {
            required property point modelData
            width: 9
            height: 9
            radius: width / 2
            x: Math.round(modelData.x - width / 2)
            y: Math.round(modelData.y - height / 2)
            color: "white"
            border.color: Kirigami.Theme.highlightColor
            border.width: 1.5
        }
    }
}
