// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// How each effect moves a small square, for its picture: where, how large, how turned and how much of
// it shows, at every moment from 0 to 1. Places are in widths of the picture, 100 of them across `mask`.
QtObject {
    id: root

    // The ones that go as another comes, the other way round.
    readonly property var twins: ({
        "fly-out": "fly-in", "crawl-out": "fly-in", "fly-in-slow": "fly-in", "peek-out": "peek-in", "disappear": "appear", "dissolve": "dissolve-in", "contract": "expand", "fade-out": "fade-in",
        "fade-out-and-swivel": "fade-in-and-swivel", "fade-out-and-zoom": "fade-in-and-zoom", "exit-ascend": "descend", "exit-descend": "ascend", "collapse": "stretchy", "ease-out": "ease-in",
        "sink-down": "rise-up", "spin-out": "spin-in", "curve-down": "curve-up", "spiral-out": "spiral-in", "swish": "whip"
    })

    // `effect` is its id, `variant` which way it goes, `at` the moment.
    function look(effect, variant, at) {
        const [, kind, own] = effect.match(/^\w+-(entrance|emphasis|exit|physics)-(.+)$/) ?? ["", "emphasis", effect]
        if (kind === "emphasis" || kind === "physics") return root.change(own, at)
        const name = root.twins[kind + "-" + own] ?? root.twins[own] ?? own
        return root.arrival(name, variant ?? "", kind === "exit" ? 1 - at : at)
    }

    // Which side it comes from: the bottom unless told.
    function side(variant) {
        const x = /left/.test(variant) ? -1 : /right/.test(variant) ? 1 : 0, y = /top/.test(variant) ? -1 : /bottom/.test(variant) ? 1 : 0
        return x || y ? { x: x, y: y } : { x: 0, y: 1 }
    }

    // p: how much of it is there.
    function arrival(name, variant, p) {
        const left = 1 - p, from = root.side(variant), across = variant.includes("horizontal") || variant === "downward" || variant === "from-top" || variant === "from-bottom"
        switch (name) {
        case "appear": return { opacity: p > 0.4 ? 1 : 0 }
        case "fade-in": return { opacity: p }
        case "flash-once": return { opacity: p > 0.15 && p < 0.85 ? 1 : 0, rays: p > 0.15 && p < 0.85 ? 1 : 0 }
        case "random": return { letter: "?", opacity: p }
        case "fly-in": return { x: from.x * left, y: from.y * left, trail: true }
        case "ease-in": return { x: -0.7 * left, opacity: p, trail: true }
        case "rise-up": return { y: 0.9 * left * (1 + 0.4 * Math.sin(p * Math.PI)), opacity: p, trail: true }
        case "ascend": return { y: 0.35 * left, opacity: p, trail: true }
        case "descend": return { y: -0.35 * left, opacity: p, trail: true }
        case "glide": return { x: -0.8 * left, opacity: p, stretch: 1 + left * 0.6, trail: true }
        case "float": return { x: 0.5 * left, y: -0.5 * left, angle: -50 * left, opacity: p, trail: true }
        case "curve-up": return { x: 0.6 * left * left, y: 0.6 * left, size: 0.5 + p / 2, opacity: p, trail: true }
        case "bounce": return { x: -0.6 * left, y: -0.45 * Math.abs(Math.cos(p * Math.PI * 2.5)) * left, trail: true }
        case "movie-credits": return { y: 1.1 * left, lines: true, trail: true }
        case "breaks": return { x: 0.9 * left * left, lean: 25 * Math.sin(p * Math.PI), trail: true }
        case "sling": return { x: 0.6 * left, y: -0.3 * left, angle: 90 * left, opacity: p, trail: true }
        case "whip": return { x: 0.5 * left, y: -0.4 * Math.sin(left * Math.PI), angle: 30 * left, opacity: p, trail: true }
        case "boomerang": return { x: 0.45 * Math.sin(left * Math.PI), y: -0.4 * left, angle: 200 * left, size: 0.4 + 0.6 * p, opacity: p, trail: true }
        case "falling-in": return { y: -0.5 * left, angle: -80 * left, opacity: p, trail: true }
        case "thread": return { x: -0.7 * left, stretch: 1 + left, height: 0.15 + 0.85 * p, trail: true }
        case "spiral-in": return { x: 0.4 * left * Math.cos(p * 7), y: 0.4 * left * Math.sin(p * 7), size: 0.2 + 0.8 * p, trail: true }
        case "zoom": return /out/.test(variant) ? { size: 1 + left * 0.9, opacity: 0.4 + 0.6 * p, rings: true } : { size: p, rings: true }
        case "magnify": return { size: p < 0.7 ? p / 0.7 * 1.3 : 1.3 - (p - 0.7), opacity: p, rings: true }
        case "fade-in-and-zoom": return { size: 0.35 + 0.65 * p, opacity: p, rings: true }
        case "expand": return { stretch: 0.7 + 0.3 * p, opacity: p }
        case "compress": return { stretch: 1.4 - 0.4 * p, opacity: p }
        case "stretchy": return across ? { height: Math.max(0.05, p) } : { stretch: Math.max(0.05, p) }
        case "unfold": return { stretch: Math.max(0.1, p), x: -0.4 * left, opacity: p, trail: true }
        case "fold": return { stretch: Math.max(0.1, p), lean: 30 * left, opacity: p }
        case "flip": return { height: Math.max(0.05, Math.abs(Math.cos(left * Math.PI * 1.5))), y: -0.3 * left, opacity: p }
        case "swivel": case "fade-in-and-swivel": return Object.assign({ opacity: name === "swivel" ? 1 : p }, across ? { height: Math.max(0.06, Math.abs(Math.cos(left * Math.PI * 2.7))) } : { stretch: Math.max(0.06, Math.abs(Math.cos(left * Math.PI * 2.7))) })
        case "spin-in": return { angle: 360 * p, size: p, turn: true }
        case "pinwheel": return { angle: 540 * p, size: 0.2 + 0.8 * p, opacity: p, turn: true }
        case "center-revolve": return { angle: 180 * left, x: 0.3 * Math.sin(left * Math.PI), opacity: p, turn: true }
        case "turn-and-grow": return { angle: -90 * left, size: 0.2 + 0.8 * p, opacity: p, turn: true }
        case "colored-lettering": return { letter: "A", tint: 1 - p, opacity: p > 0.15 ? 1 : 0 }
        case "peek-in": return { mask: root.mask("wipe", variant, p), x: from.x * left * 0.35, y: from.y * left * 0.35 }
        }
        return { mask: root.mask(name, variant, p) }
    }

    // The part of the square seen when `p` of it is, as a path in 0…100.
    function mask(name, variant, p) {
        const box = (x, y, w, h) => w > 0 && h > 0 ? `M ${x} ${y} h ${w} v ${h} h ${-w} Z ` : ""
        const chance = (i, j) => { const s = Math.sin(i * 12.9898 + (j ?? 0) * 78.233) * 43758.5453; return s - Math.floor(s) }
        const cells = [0, 1, 2, 3, 4, 5], out = variant === "out", from = root.side(variant)
        const level = variant.includes("horizontal") || variant === "downward"
        const size = p * 100
        // A slice of a pie from the top, clockwise.
        const slice = (begin, sweep) => {
            if (sweep >= 359) return box(0, 0, 100, 100)
            let path = "M 50 50 "
            for (let a = 0; a <= sweep; a += Math.max(sweep / 12, 1)) path += `L ${50 + 72 * Math.sin((begin + a) * Math.PI / 180)} ${50 - 72 * Math.cos((begin + a) * Math.PI / 180)} `
            return path + "Z "
        }
        switch (name) {
        case "venetian-blinds": return [0, 1, 2, 3].map(i => level ? box(0, i * 25, 100, 25 * p) : box(i * 25, 0, 25 * p, 100)).join("")
        case "box": return box(50 - size / 2, 50 - size / 2, size, size)
        case "checkerboard": return cells.map(i => cells.map(j => {
            const late = (i + j) % 2, w = 100 / 6, grown = Math.max(0, Math.min(1, p * 2 - late))
            return level ? box(i * w, j * w, w, w * grown) : box(i * w, j * w, w * grown, w)
        }).join("")).join("")
        case "circle": case "oval": {
            const r = size * 0.72, w = name === "oval" ? r * 0.62 : r
            return r <= 0 ? "" : `M ${50 - w} 50 a ${w} ${r} 0 1 0 ${2 * w} 0 a ${w} ${r} 0 1 0 ${-2 * w} 0 Z`
        }
        case "diamond": return `M 50 ${50 - size} L ${50 + size} 50 L 50 ${50 + size} L ${50 - size} 50 Z`
        case "plus": return box(50 - size / 2, 50 - size / 6 - size * p / 3, size, size / 3 + 2 * size * p / 3) + box(50 - size / 6 - size * p / 3, 50 - size / 2, size / 3 + 2 * size * p / 3, size)
        case "dissolve-in": return cells.concat([6, 7]).map(i => cells.concat([6, 7]).map(j => chance(i, j) < p ? box(i * 12.5, j * 12.5, 12.5, 12.5) : "").join("")).join("")
        case "random-bars": return [...Array(16).keys()].map(i => chance(i) < p ? level ? box(0, i * 6.25, 100, 6.25) : box(i * 6.25, 0, 6.25, 100) : "").join("")
        case "split": {
            const inwards = /in$/.test(variant)
            if (inwards) return level ? box(0, 0, 100, size / 2) + box(0, 100 - size / 2, 100, size / 2) : box(0, 0, size / 2, 100) + box(100 - size / 2, 0, size / 2, 100)
            return level ? box(0, 50 - size / 2, 100, size) : box(50 - size / 2, 0, size, 100)
        }
        case "diagonal-squares": return cells.map(i => {
            const reach = Math.max(0, Math.min(100, (p * 11 - i) * 100 / 6)), x = /^right/.test(variant) ? 100 - reach : 0, y = /top/.test(variant) ? 100 - (i + 1) * 100 / 6 : i * 100 / 6
            return box(x, y, reach, 100 / 6 + 0.2)
        }).join("")
        case "wedge": return slice(-180 * p, 360 * p)
        case "clock-wipe": return variant === "counter-clockwise" ? slice(-360 * p, 360 * p) : slice(0, 360 * p)
        case "wheel": {
            const spokes = parseInt(variant) || 1
            return p >= 1 ? box(0, 0, 100, 100) : [...Array(spokes).keys()].map(i => slice(i * 360 / spokes, p * 360 / spokes)).join("")
        }
        case "snake-wipe": case "spiral-wipe": {
            let count = 0
            return cells.map(j => cells.map(i => count++ < p * 36 ? box((j % 2 ? 5 - i : i) * 100 / 6, j * 100 / 6, 100 / 6 + 0.2, 100 / 6 + 0.2) : "").join("")).join("")
        }
        }
        // Wiped from a side.
        return box(from.x > 0 ? 100 - size : 0, from.y > 0 && !from.x ? 100 - size : 0, from.x ? size : 100, from.x ? 100 : size)
    }

    // An emphasis: there and back, or there to stay.
    function change(name, p) {
        const wave = Math.sin(p * Math.PI)
        switch (name) {
        case "fill-color": case "complementary-color": case "complementary-color-2": case "contrasting-color": case "color-blend": return { tint: name === "color-blend" ? wave : p }
        case "darken": return { shade: wave * 0.6 }
        case "lighten": return { shade: -wave * 0.7 }
        case "desaturate": return { grey: wave }
        case "line-color": return { hollow: true, tint: p }
        case "font": return { letter: "A", serif: p > 0.5 }
        case "font-color": case "color-over-by-word": case "color-over-by-letter": return { letter: "A", tint: p }
        case "font-size": return { letter: "A", size: 0.65 + 0.5 * p }
        case "font-style": case "style-emphasis": return { letter: "A", italic: p > 0.35, bold: p > 0.35, underline: p > 0.35 ? 1 : 0, tint: name === "style-emphasis" ? p : 0 }
        case "bold-flash": return { letter: "A", bold: p > 0.3 && p < 0.7 }
        case "bold-reveal": return { letter: "A", bold: p > 0.4 }
        case "reveal-underline": return { letter: "A", underline: p }
        case "grow-with-color": return { letter: "A", size: 0.8 + 0.4 * p, tint: p }
        case "wave": return { letter: "A", y: -0.3 * wave, trail: true }
        case "shimmer": return { letter: "A", stretch: 1 - 0.35 * wave, height: 1 + 0.2 * wave }
        case "grow-and-shrink": return { size: 0.7 + 0.5 * p, rings: true }
        case "blast": return { size: 1 + 0.35 * wave, tint: wave, rays: wave }
        case "flash-bulb": return { size: 1 + 0.15 * wave, opacity: 1 - 0.5 * wave, rays: wave }
        case "spin": return { angle: 360 * p, turn: true }
        case "transparency": return { opacity: 1 - 0.65 * p }
        case "blink": return { opacity: p > 0.45 && p < 0.7 ? 0.15 : 1, rays: p > 0.45 && p < 0.7 ? 0 : 0.8 }
        case "flicker": return { opacity: Math.floor(p * 6) % 2 ? 0.35 : 1, tint: Math.floor(p * 6) % 2 }
        case "teeter": return { angle: 14 * Math.sin(p * Math.PI * 4) }
        case "vertical-highlight": return { y: -0.35 * wave, tint: wave, trail: true }
        case "fall": case "fall-fade-out": return { y: 0.7 * p * p - 0.2, angle: 70 * p, opacity: name.endsWith("out") ? 1 - p : 1, trail: true }
        case "shoot-right-return": return { x: 0.55 * wave, y: -0.2 * wave, angle: 60 * wave, trail: true }
        case "shoot-left-return": return { x: -0.55 * wave, y: -0.2 * wave, angle: -60 * wave, trail: true }
        }
        return { size: 1 + 0.2 * wave }
    }
}
