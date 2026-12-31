// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// How each slide comes after the one before.
import { document, controller, step, read } from "uno.mjs"
import { settings, labels, described, sounds } from "animations.mjs"

let library = null
// LibreOffice's own, in sets of variants of the same one.
function sets() {
    if (library) return library
    const known = settings("/org.openoffice.Office.UI.Effects/UserInterface/Transitions"), groups = settings("/org.openoffice.Office.UI.Effects/UserInterface/TransitionSets")
    const variants = labels("TransitionVariants"), names = labels("TransitionSets"), found = {}
    for (const node of described("TransitionFiles")) {
        const id = node.UserData.find(entry => entry.Name === "preset-id")?.Value, filter = [...node][0]
        if (!id || !known.hasByName(id)) continue
        const entry = known.getByName(id), set = entry.getByName("Set"), variant = entry.getByName("Variant")
        if (!found[set]) found[set] = { id: set, name: names[set] ?? set, group: groups.getByName(set).getByName("Group"), variants: [] }
        found[set].variants.push({ id: id, name: variants[variant] ?? "", type: filter.Transition, subtype: filter.Subtype, direction: filter.Direction, color: filter.FadeColor })
    }
    // The usual ones, then the other plain ones, then the lively.
    const usual = ["fade", "cut", "push", "wipe", "cover", "uncover", "split", "shape"].filter(id => found[id])
    const order = [...usual, ...[...groups.ElementNames].filter(id => found[id] && !usual.includes(id))]
    return library = [...order.filter(id => found[id].group !== "exciting"), ...order.filter(id => found[id].group === "exciting")].map(id => found[id])
}

// { sets: [{ id, name, group, variants: [{ id, name, type, subtype, direction, color }] }], sounds: [{ name, url }] }
export function presets() { return { sets: sets(), sounds: sounds() } }

// Newer versions say who allowed a sound too.
const urlOf = sound => typeof sound === "string" ? sound : sound ? read(sound, "URL", "") : ""

function describe(page) {
    const type = page.TransitionType, subtype = page.TransitionSubtype, direction = page.TransitionDirection, color = page.TransitionFadeColor
    let set = "", variant = ""
    for (const each of type ? sets() : []) for (const one of each.variants) {
        if (one.type !== type || one.subtype !== subtype || one.direction !== direction || (one.color !== color && type === 37)) continue
        set = each.id
        variant = one.id
    }
    const sound = page.Sound
    return {
        type: type, subtype: subtype, direction: direction, color: color, set: set, variant: variant, duration: page.TransitionDuration,
        sound: sound === true ? "stop" : urlOf(sound), loop: page.LoopSound, after: page.Change === 1 ? page.HighResDuration : -1
    }
}
const pagesOf = slides => slides === "all" ? [...document().DrawPages] : slides.map(at => document().DrawPages[at]).filter(page => page)

// What the slides (by their numbers from 0) share; null for what differs.
export function transition({ slides }) {
    const pages = pagesOf(slides ?? [])
    if (!pages.length) pages.push(controller().CurrentPage)
    const [first, ...others] = pages.map(describe)
    for (const other of others) for (const name in first) if (first[name] !== other[name]) first[name] = null
    return first
}

// { variant: an id of `presets`, "" for none; duration, sound, loop, after }, any of them; -1 after: on a click.
export function set({ slides, values, title }) {
    const wanted = {}
    if ("variant" in values) {
        const variant = sets().reduce((all, one) => all.concat(one.variants), []).find(one => one.id === values.variant)
        Object.assign(wanted, { TransitionType: variant?.type ?? 0, TransitionSubtype: variant?.subtype ?? 0, TransitionDirection: variant?.direction ?? true, TransitionFadeColor: variant?.color ?? 0 })
    }
    if ("duration" in values) wanted.TransitionDuration = values.duration
    if ("sound" in values) wanted.Sound = values.sound === "stop" ? true : values.sound
    if ("loop" in values) wanted.LoopSound = values.loop
    if ("after" in values) {
        wanted.Change = values.after < 0 ? 0 : 1
        if (values.after >= 0) wanted.HighResDuration = values.after
    }
    apply(pagesOf(slides), wanted, title)
    return transition({ slides: slides === "all" ? [] : slides })
}
const all = ["TransitionType", "TransitionSubtype", "TransitionDirection", "TransitionFadeColor", "TransitionDuration", "Sound", "LoopSound", "Change", "HighResDuration"]
// Gives every slide what slide `from` has.
export function spread({ from, title }) {
    const page = document().DrawPages[from], wanted = {}
    for (const name of all) wanted[name] = page[name]
    if (wanted.Sound !== true) wanted.Sound = urlOf(wanted.Sound)
    apply([...document().DrawPages], wanted, title)
}
function apply(pages, wanted, title) {
    const undo = [], redo = [], modified = [document(), "setModified", [true]]
    for (const page of pages) {
        const change = (name, value) => {
            const before = page[name]
            undo.push([page, name, [name === "Sound" && before !== true ? urlOf(before) : before]])
            redo.push([page, name, [value]])
            page[name] = value
        }
        for (const name in wanted) {
            // Stopping the sound before is a thing of its own, that a sound does not take back.
            if (name === "Sound" && wanted[name] !== true) change(name, false)
            change(name, wanted[name])
        }
        if ("Sound" in wanted) undo.push([page, "Sound", [false]])
    }
    document().setModified(true)
    // Undone from the last to the first.
    step(title ?? "", [...undo.reverse(), modified], [...redo, modified])
}
