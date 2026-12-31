// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// What the pointer is for in a slide show, and what was drawn on the slides. Places are parts of the slide, so
// that all its windows show the same.
QtObject {
    id: tools

    // "" for clicking, or "laser", "pen", "eraser".
    property string tool: ""
    property color color
    // Of the slide's width.
    property real width
    // The slide that is up, -1 for none.
    property int slide: -1
    property real aspect: 16 / 9
    // Where the pointer is on it, for the laser and the eraser; null when it is elsewhere.
    property var at: null
    // { slide: [{ color, width, points: [point…] }] }, and the one being drawn.
    property var strokes: ({})
    property var live: null
    readonly property var here: tools.strokes[tools.slide] ?? []

    function pick(tool) { tools.lift(); tools.tool = tools.tool === tool ? "" : tool }
    function reset() { tools.tool = ""; tools.at = null; tools.live = null; tools.strokes = {} }

    function press(at) {
        if (tools.tool === "pen") tools.live = { color: String(tools.color), width: tools.width, points: [at] }
        else if (tools.tool === "eraser") tools.erase(at)
    }
    function drag(at) {
        if (tools.tool === "eraser") return tools.erase(at)
        if (!tools.live) return
        const last = tools.live.points[tools.live.points.length - 1]
        if (Math.hypot(at.x - last.x, (at.y - last.y) / tools.aspect) < 0.0015) return
        tools.live = Object.assign({}, tools.live, { points: [...tools.live.points, at] })
    }
    // The pen leaves the slide: what it drew stays.
    function lift() {
        if (!tools.live) return
        const done = tools.live
        tools.live = null
        tools.put([...tools.here, done])
    }
    function put(strokes) { tools.strokes = Object.assign({}, tools.strokes, { [tools.slide]: strokes }) }
    function clear() { tools.live = null; tools.put([]) }
    readonly property real eraserSize: 0.03
    function erase(at) {
        // From the line between two of its points, which are far apart where the pen was fast.
        const away = (a, b) => {
            const across = b.x - a.x, down = (b.y - a.y) / tools.aspect, dx = at.x - a.x, dy = (at.y - a.y) / tools.aspect
            const part = Math.max(0, Math.min(1, (dx * across + dy * down) / (across * across + down * down || 1)))
            return Math.hypot(dx - part * across, dy - part * down)
        }
        const left = tools.here.filter(s => !s.points.some((p, i) => away(p, s.points[i + 1] ?? p) < tools.eraserSize / 2 + s.width / 2))
        if (left.length !== tools.here.length) tools.put(left)
    }
    // All that is there: [{ slide, color, width, points }].
    function drawings() {
        tools.lift()
        const made = []
        for (const slide in tools.strokes) for (const s of tools.strokes[slide]) made.push({ slide: Number(slide), color: s.color, width: s.width, points: s.points.map(p => [p.x, p.y]) })
        return made
    }
    // A stroke as an SVG path, its corners rounded.
    function path(points, width, height) {
        const at = p => (p.x * width).toFixed(2) + " " + (p.y * height).toFixed(2)
        if (points.length < 3) return "M " + at(points[0]) + " L " + at(points[points.length - 1]) + (points.length === 1 ? " l 0.01 0" : "")
        let path = "M " + at(points[0])
        for (let i = 1; i < points.length - 1; ++i) path += " Q " + at(points[i]) + " " + at(i === points.length - 2 ? points[i + 1] : Qt.point((points[i].x + points[i + 1].x) / 2, (points[i].y + points[i + 1].y) / 2))
        return path
    }
}
