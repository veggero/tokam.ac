// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What moves on the slide shown, and which of it is picked: for the row, the panel and the numbers on
// the slide. Picking an effect selects its object, and selecting an object picks its effects.
QtObject {
    id: root

    required property Office.OfficeDocument document
    property bool active: false
    // Plays these effects, or all without any.
    signal play(var effects)

    // Every effect there is: { classes: [{ id, categories: [{ id, name, effects: [ids] }] }], effects: { id: {…} }, sounds }.
    property var library: ({ classes: [], effects: {}, sounds: [] })
    readonly property var effects: root.query.value?.effects ?? []
    readonly property var objects: root.query.value?.objects ?? []
    readonly property bool ready: root.query.value !== undefined
    // How many things an effect would go to, and whether there is text in them.
    readonly property int targets: root.query.value?.targets ?? 0
    readonly property bool hasText: root.query.value?.hasText ?? false
    readonly property var held: (root.query.value?.held ?? []).filter(shape => shape >= 0)
    readonly property bool hasMedia: root.held.some(shape => root.objects[shape]?.kind === "MediaShape") || root.pickedEffects.some(effect => effect.kind === "MediaShape")
    // The slide's, in 1/100 mm.
    readonly property var size: root.query.value?.size ?? [1, 1]

    // By their ids: their places in the list.
    property var picked: []
    readonly property var pickedEffects: root.picked.map(id => root.effects[id]).filter(effect => effect)
    readonly property var first: root.pickedEffects[0] ?? null
    // What the picked effects say of something: null where they differ.
    function shared(name) {
        const said = root.pickedEffects.map(effect => effect[name])
        return said.every(one => JSON.stringify(one) === JSON.stringify(said[0])) ? said[0] : null
    }

    readonly property Office.OfficeQuery query: Office.OfficeQuery {
        document: root.document
        script: "animations.effects"
        active: root.active
        onValueChanged: root.follow()
    }
    property string slide
    property string was: ""
    property bool selecting: false
    function follow() {
        const now = root.query.value
        if (!now) return
        const held = JSON.stringify(now.held ?? JSON.parse(root.was || "[]"))
        const moved = now.slide !== root.slide, others = held !== root.was && !root.selecting
        root.slide = now.slide
        if (moved) root.drawing = ""
        root.was = held
        const objects = JSON.stringify([...new Set(root.pickedEffects.map(effect => effect.shape))].sort())
        if (moved || (others && objects !== JSON.stringify([...(now.held ?? [])].sort()))) root.picked = now.selected ?? []
        else if (root.picked.some(id => id >= now.effects.length)) root.picked = root.picked.filter(id => id < now.effects.length)
    }

    function pick(ids) {
        root.picked = ids
        if (!ids.length) return
        root.selecting = true
        root.document.call("animations.select", { ids: ids }, () => {
            root.selecting = false
            root.query.refresh()
        })
    }
    // Runs one of animations.mjs' changes, whose answer is how things are after it.
    function change(name, values, plays) {
        root.document.call("animations." + name, values, answer => {
            if (!answer) return
            root.picked = answer.selected ?? []
            root.query.expect({ slide: answer.slide, effects: answer.effects })
            if (plays && root.pickedEffects.length) root.play(root.pickedEffects)
        })
    }
    function set(values, title, plays) { if (root.picked.length) root.change("set", { ids: root.picked, values: values, title: title }, plays) }
    function add(effect, values) { root.change("add", Object.assign({ effect: effect, title: i18nc("@action:undo", "Add Effect") }, values), true) }
    function replace(effect, values) { root.change("replace", Object.assign({ ids: root.picked, effect: effect, title: i18nc("@action:undo", "Change Effect") }, values), true) }
    // object: the one on the slide whose click starts them, by its place.
    function start(trigger, object) { root.set({ trigger: trigger, object: object ?? -1 }, i18nc("@action:undo", "Effect Start")) }
    // What was picked from the effects: in the place of the ones picked, or one more.
    function choose(entry, more) {
        if (entry.id === root.drawnPath) root.drawing = more ? "add" : "replace"
        else if (more) root.add(entry.id)
        else if (entry.id === "") root.remove()
        else if (root.first?.effect === entry.id) root.play(root.pickedEffects)
        else root.replace(entry.id)
    }
    // A path to be drawn by hand on the slide: "add", "replace", or "" when none is.
    property string drawing: ""
    readonly property string drawnPath: "libo-motionpath-freeform-line"
    function drawn(path) {
        const more = root.drawing === "add"
        root.drawing = ""
        if (more) root.add(root.drawnPath, { path: path })
        else root.replace(root.drawnPath, { path: path })
    }
    function remove() { if (root.picked.length) root.change("remove", { ids: root.picked, title: i18ncp("@action:undo", "Remove Effect", "Remove Effects", root.picked.length) }) }
    function move(before, sequence) {
        root.change("move", { ids: root.picked, before: before, sequence: sequence, title: i18nc("@action:undo", "Reorder Effects") })
        // How it will be, not to jump back until it is.
        const moving = root.picked.slice().sort((a, b) => a - b), rest = root.effects.filter(effect => !moving.includes(effect.id))
        const at = before >= 0 ? rest.findIndex(effect => effect.id >= before && effect.sequence === sequence) : -1
        const end = rest.reduce((end, effect, i) => effect.sequence <= sequence ? i + 1 : end, 0)
        rest.splice(at < 0 ? end : at, 0, ...moving.map(id => Object.assign({}, root.effects[id], { sequence: sequence })))
        let click = 0
        root.query.expect({ effects: rest.map((effect, i) => Object.assign({}, effect, { id: i, click: effect.sequence ? 1 : effect.trigger === "click" ? ++click : click })) })
        root.picked = rest.map((effect, i) => moving.includes(effect.id) ? i : -1).filter(i => i >= 0)
    }
    // The picked ones one place up or down in their list.
    function shift(by) {
        const same = root.effects.filter(effect => effect.sequence === root.first.sequence), ids = same.map(effect => effect.id)
        const picked = root.picked.filter(id => ids.includes(id)).sort((a, b) => a - b)
        const at = ids.indexOf(by < 0 ? picked[0] : picked[picked.length - 1]) + by
        if (at < 0 || at >= ids.length) return
        root.move(by < 0 ? ids[at] : ids[at + 1] ?? -1, root.first.sequence)
    }
    readonly property bool canRise: !!root.first && root.effects.some(effect => effect.sequence === root.first.sequence && effect.id < Math.min(...root.picked))
    readonly property bool canSink: !!root.first && root.effects.some(effect => effect.sequence === root.first.sequence && effect.id > Math.max(...root.picked))

    // When each effect starts and ends, in seconds from the click that brings it, and the longest wait between two clicks.
    readonly property var times: {
        const times = []
        let longest = 0, click = null, begin = 0, end = 0
        for (const effect of root.effects) {
            const step = effect.sequence + "." + effect.click
            if (step !== click) { begin = 0; end = 0; click = step }
            if (effect.trigger === "after") begin = end
            const from = begin + effect.delay, to = from + effect.whole
            end = Math.max(end, to)
            longest = Math.max(longest, end)
            times.push({ from: from, to: to })
        }
        return { effects: times, longest: Math.max(longest, 0.5) }
    }

    // --- Words

    readonly property var classes: [
        { id: "entrance", text: i18nc("effects that bring an object", "Entrance"), icon: "entrance_animations" },
        { id: "emphasis", text: i18nc("effects on an object already there", "Emphasis"), icon: "edit_animation" },
        { id: "exit", text: i18nc("effects that take an object away", "Exit"), icon: "exit_animations" },
        { id: "path", text: i18nc("effects that move an object along a path", "Motion"), icon: "motion_path_animations" },
        { id: "media", text: i18nc("effects on a sound or a video", "Media"), icon: "media-playback-start" }
    ]
    // "Title", "Picture": what an object with no name and no text is called.
    readonly property var kinds: ({
        TitleTextShape: i18nc("an object of a slide", "Title"), SubtitleShape: i18nc("an object of a slide", "Subtitle"), OutlinerShape: i18nc("an object of a slide", "Text"), TextShape: i18nc("an object of a slide", "Text Box"),
        GraphicObjectShape: i18nc("an object of a slide", "Picture"), GroupShape: i18nc("an object of a slide", "Group"), LineShape: i18nc("an object of a slide", "Line"), PolyLineShape: i18nc("an object of a slide", "Line"),
        OpenBezierShape: i18nc("an object of a slide", "Curve"), ClosedBezierShape: i18nc("an object of a slide", "Curve"), ConnectorShape: i18nc("an object of a slide", "Connector"), TableShape: i18nc("an object of a slide", "Table"),
        ChartShape: i18nc("an object of a slide", "Chart"), OLE2Shape: i18nc("an object of a slide", "Object"), MediaShape: i18nc("an object of a slide", "Media"), EllipseShape: i18nc("an object of a slide", "Ellipse"), RectangleShape: i18nc("an object of a slide", "Rectangle")
    })
    // As one knows it: its words, then its name.
    function objectName(object) { return object?.text || object?.name || root.kinds[object?.kind] || i18nc("an object of a slide", "Shape") }
    // When an effect starts, all of it: "On click of “Button”".
    function startOf(effect) { return effect.object ? i18nc("@item when an effect starts, %1 is an object", "On Click of “%1”", root.objectName(effect.object)) : root.triggerOf(effect.trigger).text }
    function className(id) { return root.classes.find(one => one.id === id)?.text ?? "" }
    readonly property var triggers: [
        { id: "click", text: i18nc("@item when an effect starts", "On Click"), icon: "input-mouse-click-left" },
        { id: "with", text: i18nc("@item when an effect starts", "With Previous"), icon: "office-animation-with" },
        { id: "after", text: i18nc("@item when an effect starts", "After Previous"), icon: "office-animation-after" }
    ]
    function triggerOf(id) { return root.triggers.find(one => one.id === id) ?? root.triggers[0] }

    function nameOf(id) {
        const known = root.library.effects[id]
        if (!known) return id.startsWith("libo-motionpath-") ? i18nc("an effect along a path of one's own", "Drawn Path") : ""
        if (known.class === "media") return id.endsWith("start") ? i18nc("an effect on a video", "Play") : id.endsWith("stop") ? i18nc("an effect on a video", "Stop") : i18nc("an effect on a video", "Pause or Go On")
        if (known.name !== id) return known.name
        // Those LibreOffice has no name for, as it calls them itself.
        const words = id.replace(/^\w+-\w+-/, "").replace(/-/g, " ")
        return words.charAt(0).toUpperCase() + words.slice(1)
    }
    function titleOf(effect) { return root.nameOf(effect.effect) || (effect.path ? root.nameOf(root.drawnPath) : root.className(effect.class)) }
    function variantOf(effect) {
        const variant = root.library.effects[effect.effect]?.variants.find(one => one.id === effect.variant)
        return variant ? root.variantName(effect.effect, variant) : ""
    }
    // Which way an effect goes, in words; LibreOffice has numbers for some.
    function variantName(effect, variant) {
        if (effect.endsWith("-wheel")) return i18np("%1 spoke", "%1 spokes", Number(variant.id))
        if (variant.id === "20") return i18nc("a zoom", "In to screen bottom")
        if (variant.id === "544") return i18nc("a zoom", "Out to screen center")
        return variant.name
    }
    function entryOf(id) {
        const known = root.library.effects[id]
        if (!known) return null
        return { id: id, text: root.nameOf(id), kind: known.class, path: known.path, variant: known.standard, keywords: root.className(known.class) }
    }
    // The groups of a class, without what only text does where there is none.
    function sectionsOf(kind) {
        const found = root.library.classes.find(one => one.id === kind)
        const own = kind === "path" ? [{ title: "", entries: [{ id: root.drawnPath, text: i18n("Draw a Path"), kind: "path", path: "M 0 0 C 0.1 -0.3 0.2 -0.3 0.25 0 C 0.3 0.3 0.4 0.3 0.5 0", variant: "" }] }] : []
        return own.concat((found?.categories ?? []).map(category => ({
            title: category.name,
            entries: category.effects.filter(id => root.library.effects[id] && (root.hasText || !root.library.effects[id].textOnly)).map(root.entryOf)
        })))
    }
    // Those of the row: the ones used most, and the picked one.
    readonly property var usual: {
        const ids = ["ooo-entrance-appear", "ooo-entrance-fade-in", "ooo-entrance-fly-in", "ooo-entrance-wipe", "ooo-entrance-zoom", "ooo-emphasis-spin", "ooo-emphasis-grow-and-shrink", "ooo-exit-fade-out", "ooo-exit-fly-out", "ooo-exit-disappear"]
        if (root.first && !ids.includes(root.first.effect)) ids.push(root.first.effect)
        return [{ id: "", text: i18nc("no effect", "None"), kind: "" }, ...ids.map(id => root.entryOf(id) ?? (id === root.drawnPath ? { id: id, text: root.nameOf(id), kind: "path", path: root.first.path, variant: "" } : null)).filter(entry => entry)]
    }

    onActiveChanged: { root.load(); if (!root.active) root.drawing = "" }
    Component.onCompleted: root.load()
    property bool asked: false
    function load() {
        if (root.asked || !root.active) return
        root.asked = true
        root.document.call("animations.presets", {}, answer => root.library = answer)
    }
}
