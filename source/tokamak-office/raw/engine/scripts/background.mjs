// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What is behind slides, told and set as objects.mjs does for what is on them (see ObjectLook).
import { asList, document, controller, hold, read, release, service, step } from "uno.mjs"
import { leaves } from "objects.mjs"

const names = ["FillStyle", "FillColor", "FillTransparence", "FillGradient", "FillGradientName", "FillHatch", "FillBackground", "FillBitmapName", "FillBitmapMode", "FillBitmapSizeX", "FillBitmapSizeY",
    "FillBitmapPositionOffsetX", "FillBitmapPositionOffsetY", "FillBitmapRectanglePoint"]
// A slide shows its own, or its master's.
const pagesOf = slides => read(controller(), "IsMasterPageMode", false) ? [controller().CurrentPage] : slides.map(at => document().DrawPages.getByIndex(at))
const own = page => read(page, "Background", null)
const shown = page => own(page) ?? ("MasterPage" in page ? own(page.MasterPage) : null)

export function look({ slides }) {
    const pages = pagesOf(slides), out = { count: pages.length, kind: "slide", parts: ["slide"], own: pages.some(page => own(page) !== null) }
    const all = pages.map(shown)
    for (const name of names) {
        const values = all.map(back => back ? read(back, name, null) : name === "FillStyle" ? "NONE" : null)
        out[name] = values.every(value => JSON.stringify(value) === JSON.stringify(values[0])) ? values[0] : null
    }
    return out
}

// The colors the first slides are made of: white, then the most used first.
export function colors() {
    const used = { [0xffffff]: Infinity }, count = color => { if (color >= 0) used[color] = (used[color] ?? 0) + 1 }
    for (const page of Array.from(document().DrawPages).slice(0, 12)) {
        const back = shown(page)
        for (const shape of [...(back ? [back] : []), ...leaves(Array.from(page))]) {
            if (read(shape, "FillStyle", "NONE") === "SOLID") count(shape.FillColor)
            count(read(shape, "CharColor", -1))
        }
    }
    return Object.keys(used).map(Number).sort((a, b) => used[b] - used[a])
}

let held = null
function keep(pages, title) {
    if (!held) held = { was: pages.map(page => {
        const before = own(page)
        if (before) hold(before)
        return { page: hold(page), before: before }
    }) }
    held.title = title
}
export function set({ slides, values, title, live }) {
    const pages = pagesOf(slides)
    keep(pages, title)
    for (const page of pages) {
        const from = shown(page), back = document().createInstance("com.sun.star.drawing.Background")
        for (const name of names) {
            const value = from ? read(from, name, null) : null
            // A name goes with what it names, which another document may call otherwise.
            if (value !== null && !(name.endsWith("Name") && !value)) back[name] = value
        }
        for (const name in values) {
            const value = values[name], struct = value && typeof value === "object" && !Array.isArray(value) && !value.__id
            back[name] = struct ? Object.assign({}, back[name], value) : value
        }
        page.Background = back
    }
    if (!live) settle()
}
// The master's again.
export function reset({ slides, title }) {
    const pages = pagesOf(slides)
    keep(pages, title)
    pages.forEach(page => page.Background = null)
    settle()
}
export function settle() {
    if (!held) return
    const { title, was } = held, modified = [document(), "setModified", [true]]
    held = null
    document().setModified(true)
    step(title, [...was.map(w => [w.page, "Background", [w.before]]), modified], [...was.map(w => [w.page, "Background", [own(w.page)]]), modified])
    was.forEach(w => { release(w.page); if (w.before) release(w.before) })
}
export function fillWith({ slides, url, title }) {
    const graphic = service("com.sun.star.graphic.GraphicProvider").queryGraphic(asList({ URL: url }))
    if (!graphic) return false
    set({ slides: slides, values: { FillBitmap: graphic, FillStyle: "BITMAP", FillBitmapMode: "STRETCH" }, title: title })
    return true
}
