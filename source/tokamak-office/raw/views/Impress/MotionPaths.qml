// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// The way an effect moves an object along: an SVG path in parts of the slide, from the middle of the
// object. Read as points { x, y, c1, c2, begins, closes }: where each piece ends, with the two controls
// of a curved one; the first of each stretch begins it.
QtObject {
    id: root

    function parse(path) {
        const points = []
        let at = { x: 0, y: 0 }, start = at, last = null
        // A number may have an "e" of its own.
        for (const piece of (path ?? "").match(/[a-zA-Z](?:[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?|[\s,])*/g) ?? []) {
            const letter = piece[0], rest = piece.slice(1)
            const kind = letter.toUpperCase(), own = letter !== kind
            const numbers = (rest.match(/[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?/g) ?? []).map(Number)
            const point = i => ({ x: numbers[i] + (own ? at.x : 0), y: numbers[i + 1] + (own ? at.y : 0) })
            const go = (to, c1, c2) => {
                points.push({ x: to.x, y: to.y, c1: c1 ?? null, c2: c2 ?? null, begins: false, closes: false })
                at = to
            }
            if (kind === "Z") {
                if (Math.abs(at.x - start.x) + Math.abs(at.y - start.y) > 0.0005) go(start)
                if (points.length) points[points.length - 1].closes = true
                continue
            }
            // LibreOffice's own end of a path.
            if (kind === "E") break
            const size = ({ M: 2, L: 2, H: 1, V: 1, C: 6, S: 4, Q: 4, T: 2 })[kind]
            for (let i = 0; size && i + size <= numbers.length; i += size) {
                switch (kind) {
                case "M":
                    go(point(i))
                    if (!i) { start = at; points[points.length - 1].begins = true }
                    break
                case "L": case "T": go(point(i)); break
                case "H": go({ x: numbers[i] + (own ? at.x : 0), y: at.y }); break
                case "V": go({ x: at.x, y: numbers[i] + (own ? at.y : 0) }); break
                case "C": last = point(i + 2); go(point(i + 4), point(i), last); break
                case "S": {
                    const c1 = last ? { x: 2 * at.x - last.x, y: 2 * at.y - last.y } : at
                    last = point(i)
                    go(point(i + 2), c1, last)
                    break
                }
                case "Q": {
                    const c = point(i), to = point(i + 2)
                    go(to, { x: at.x + (c.x - at.x) * 2 / 3, y: at.y + (c.y - at.y) * 2 / 3 }, { x: to.x + (c.x - to.x) * 2 / 3, y: to.y + (c.y - to.y) * 2 / 3 })
                    break
                }
                }
            }
        }
        return points
    }

    // Written with every number passed through `place`: as LibreOffice keeps it, or in the pixels of a picture.
    function write(points, place = p => ({ x: +p.x.toFixed(5), y: +p.y.toFixed(5) })) {
        return points.map(point => {
            const say = p => { const at = place(p); return at.x + " " + at.y }
            const words = point.begins ? "M " + say(point) : point.c1 ? "C " + say(point.c1) + " " + say(point.c2) + " " + say(point) : "L " + say(point)
            return point.closes ? words + " Z" : words
        }).join(" ")
    }

    function bounds(points) {
        const all = points.reduce((all, p) => all.concat(p.c1 ? [p, p.c1, p.c2] : [p]), [])
        const xs = all.map(p => p.x), ys = all.map(p => p.y)
        const left = Math.min(...xs), top = Math.min(...ys)
        return Qt.rect(left, top, Math.max(...xs) - left, Math.max(...ys) - top)
    }
    // The path as large as a square of this side allows, `aspect` as wide as high is a slide.
    function fitted(path, side, margin, aspect = 16 / 9) {
        const points = root.parse(path)
        if (!points.length) return ""
        const box = root.bounds(points), width = Math.max(box.width * aspect, 0.001), height = Math.max(box.height, 0.001)
        const scale = (side - margin * 2) / Math.max(width, height)
        return root.write(points, p => ({
            x: +(side / 2 + ((p.x - box.x) * aspect - width / 2) * scale).toFixed(2),
            y: +(side / 2 + (p.y - box.y - height / 2) * scale).toFixed(2)
        }))
    }

    // A line drawn by hand, as few smooth curves: the points that matter, joined by curves that pass through them.
    function smooth(drawn, tolerance) {
        const keep = root.simplify(drawn, tolerance)
        if (keep.length < 3) return keep.map((p, i) => ({ x: p.x, y: p.y, c1: null, c2: null, begins: i === 0, closes: false }))
        return keep.map((p, i) => {
            if (!i) return { x: p.x, y: p.y, c1: null, c2: null, begins: true, closes: false }
            const before = keep[Math.max(0, i - 2)], from = keep[i - 1], after = keep[Math.min(keep.length - 1, i + 1)]
            return { x: p.x, y: p.y, begins: false, closes: false,
                     c1: { x: from.x + (p.x - before.x) / 6, y: from.y + (p.y - before.y) / 6 }, c2: { x: p.x - (after.x - from.x) / 6, y: p.y - (after.y - from.y) / 6 } }
        })
    }
    function simplify(points, tolerance) {
        if (points.length < 3) return points
        const a = points[0], b = points[points.length - 1], length = Math.hypot(b.x - a.x, b.y - a.y)
        let far = 0, at = 0
        for (let i = 1; i < points.length - 1; ++i) {
            const p = points[i]
            const off = length < 1e-6 ? Math.hypot(p.x - a.x, p.y - a.y) : Math.abs((b.x - a.x) * (a.y - p.y) - (a.x - p.x) * (b.y - a.y)) / length
            if (off > far) { far = off; at = i }
        }
        if (far <= tolerance) return [a, b]
        return [...root.simplify(points.slice(0, at + 1), tolerance), ...root.simplify(points.slice(at), tolerance).slice(1)]
    }

    // The points with number `at` moved there, the controls beside it going along; the first of a
    // closed path is its last too.
    function moved(points, at, to) {
        const dx = to.x - points[at].x, dy = to.y - points[at].y
        const along = p => p && { x: p.x + dx, y: p.y + dy }
        const twins = [at]
        const last = points.length - 1
        if (points[last]?.closes && (at === 0 || at === last)) twins.push(at === 0 ? last : 0)
        return points.map((p, i) => {
            const next = Object.assign({}, p)
            if (twins.includes(i)) Object.assign(next, { x: p.x + dx, y: p.y + dy, c2: along(p.c2) })
            if (twins.includes(i - 1)) next.c1 = along(p.c1)
            return next
        })
    }
    // One more point half way to number `at`, the line staying as it was.
    function split(points, at) {
        const from = points[at - 1], to = points[at], half = (a, b) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 })
        const next = Object.assign({ begins: false, closes: false, c1: null, c2: null }, half(from, to)), end = Object.assign({}, to)
        if (to.c1) {
            const a = half(from, to.c1), b = half(to.c1, to.c2), c = half(to.c2, to), d = half(a, b), e = half(b, c)
            Object.assign(next, half(d, e), { c1: a, c2: d })
            Object.assign(end, { c1: e, c2: c })
        }
        return [...points.slice(0, at), next, end, ...points.slice(at + 1)]
    }
    function without(points, at) {
        const next = points[at + 1]
        return [...points.slice(0, at), next.c1 && points[at].c1 ? Object.assign({}, next, { c1: points[at].c1 }) : next, ...points.slice(at + 2)]
    }
}
