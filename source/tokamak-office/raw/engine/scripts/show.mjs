// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What the slide show has to know: the slides, how they follow each other, and what moves on them.
import { document, undoable, read, partsOf, change, step, struct, hash, shapeHash, same, supports, typed, countParts } from "uno.mjs"

function* pages() { for (const page of document().DrawPages) yield page }
function pageAt(index) { return document().DrawPages.getByIndex(index) }
function indexOf(page) {
    let index = 0
    for (const other of pages()) {
        if (same(other, page)) return index
        ++index
    }
    return -1
}

// { type, subtype, direction, color } as the shaders are asked for it, with how long it takes.
function transitionOf(page) {
    return { type: read(page, "TransitionType", 0), subtype: read(page, "TransitionSubtype", 0), direction: read(page, "TransitionDirection", true),
        color: read(page, "TransitionFadeColor", 0), duration: read(page, "TransitionDuration", 0) }
}

function* shapesOf(group) {
    for (const shape of group) {
        yield shape
        if (read(shape, "ShapeType", "") === "com.sun.star.drawing.GroupShape") yield* shapesOf(shape)
    }
}

function paragraphsOf(shape) {
    const lines = []
    for (const paragraph of shape.Text) lines.push(paragraph.String)
    return lines
}

function titleOf(page) {
    for (const shape of page) {
        if (!/presentation\.(TitleTextShape|TitleShape)$/.test(shape.ShapeType)) continue
        if (read(shape, "IsEmptyPresentationObject", false)) continue
        const text = shape.String.replace(/\s+/g, " ").trim()
        if (text) return text
    }
    return ""
}

// Everything there is to know before the first slide is up.
export function presentation() {
    const slides = []
    for (const page of pages()) {
        const sound = read(page, "Sound", null)
        slides.push({
            hash: hash(page), name: page.Name, title: titleOf(page), hidden: !read(page, "Visible", true), transition: transitionOf(page),
            // A file, or that the one going on is to stop.
            sound: typeof sound === "string" ? sound : "", stopsSound: sound === true, loopsSound: read(page, "LoopSound", false),
            after: read(page, "Change", 0) === 1 ? read(page, "HighResDuration", read(page, "Duration", 0)) : -1,
        })
    }
    const first = pageAt(0)
    return { width: first.Width, height: first.Height, slides: slides, settings: settings(), shows: customShows() }
}

// --- One slide ---

// What an animation is told may be a number, a formula, a colour, two of something, or an event.
function plain(value) {
    if (value === undefined || value === null) return null
    if (Array.isArray(value)) return value.map(plain)
    if (typeof value !== "object") return value
    if ("First" in value) return [plain(value.First), plain(value.Second)]
    if ("Trigger" in value) return { trigger: value.Trigger, offset: plain(value.Offset) ?? 0, source: value.Source ? targetOf(value.Source) : "", node: value.Source && !targetOf(value.Source) ? hash(value.Source) : "" }
    return null
}
// The name of the layer an animation is of: the shape's, or "shape_n" for its paragraph n.
function targetOf(target) {
    if (!target) return ""
    if ("Paragraph" in target && "Shape" in target) return hash(target.Shape) + "_" + target.Paragraph
    return supports(target, "drawing.Shape") || "ShapeType" in target ? hash(target) : ""
}

const nodeProperties = {
    begin: "Begin", duration: "Duration", end: "End", endSync: "EndSync", repeatCount: "RepeatCount", repeatDuration: "RepeatDuration", fill: "Fill", fillDefault: "FillDefault",
    restart: "Restart", restartDefault: "RestartDefault", acceleration: "Acceleration", decelerate: "Decelerate", autoReverse: "AutoReverse",
}
const animateProperties = {
    attribute: "AttributeName", values: "Values", keyTimes: "KeyTimes", calcMode: "CalcMode", accumulate: "Accumulate", additive: "Additive", from: "From", to: "To", by: "By", formula: "Formula", subItem: "SubItem",
}
const ownProperties = {
    3: { iterateType: "IterateType", iterateInterval: "IterateInterval", subItem: "SubItem" },
    4: animateProperties, 5: animateProperties, 6: Object.assign({ path: "Path" }, animateProperties),
    7: Object.assign({ colorSpace: "ColorInterpolation", colorDirection: "Direction" }, animateProperties),
    8: Object.assign({ transform: "TransformType" }, animateProperties),
    9: { transition: "Transition", subtype: "Subtype", direction: "Direction", color: "FadeColor", mode: "Mode", subItem: "SubItem" },
    10: { volume: "Volume" }, 11: { command: "Command" }, 12: { velocityX: "StartVelocityX", velocityY: "StartVelocityY", density: "Density", bounciness: "Bounciness" },
}

function nodeOf(node) {
    const type = node.Type
    const made = { type: type, id: hash(node) }
    for (const properties of [nodeProperties, ownProperties[type] ?? {}]) {
        for (const name in properties) {
            const value = plain(read(node, properties[name], null))
            if (value !== null && value !== "" && !(Array.isArray(value) && !value.length)) made[name] = value
        }
    }
    const target = read(node, "Target", null)
    if (target) made.target = targetOf(target)
    if (type === 10) {
        const source = read(node, "Source", null)
        if (typeof source === "string") made.source = source
    }
    if (type === 11) {
        made.parameters = {}
        for (const parameter of read(node, "Parameter", null) ?? []) made.parameters[parameter.Name] = plain(parameter.Value)
    }
    if (type === 3 && made.iterateType && target) {
        const line = "Paragraph" in target ? target.Paragraph : -1
        made.parts = paragraphsOf(line < 0 ? target : target.Shape).reduce((sum, text, i) => sum + (line < 0 || i === line ? countParts(text, made.iterateType) : 0), 0)
    }
    for (const entry of read(node, "UserData", []) ?? []) made[{ "node-type": "nodeType", "preset-id": "preset", "preset-class": "presetClass", "master-element": "master" }[entry.Name] ?? entry.Name] = plain(entry.Value)
    if (type <= 3 && "createEnumeration" in node) made.children = partsOf(node).map(nodeOf)
    return made
}

const actions = { PREVPAGE: "previous", NEXTPAGE: "next", FIRSTPAGE: "first", LASTPAGE: "last", STOPPRESENTATION: "end", BOOKMARK: "slide", DOCUMENT: "open", PROGRAM: "open", SOUND: "sound", INVISIBLE: "hide", VANISH: "hide" }

function rectOf(shape) {
    const r = shape.BoundRect
    return [r.X, r.Y, r.Width, r.Height]
}

// Where a bookmark goes: a slide's name, "#Slide 3", or an object's name on a slide.
function slideNamed(bookmark) {
    const name = decodeURIComponent(bookmark.replace(/^#/, ""))
    let index = 0
    for (const page of pages()) {
        if (page.Name === name) return index
        ++index
    }
    index = 0
    for (const page of pages()) {
        for (const shape of page) if (read(shape, "Name", "") === name) return index
        ++index
    }
    const numbered = name.match(/(\d+)$/)
    return numbered && Number(numbered[1]) <= index ? Number(numbered[1]) - 1 : -1
}

export function slide({ index }) {
    const page = pageAt(index)
    const links = [], media = []
    let linkedText = false
    for (const shape of shapesOf(page)) {
        const type = shape.ShapeType
        const does = actions[read(shape, "OnClick", "NONE")]
        if (does) {
            const mark = read(shape, "Bookmark", "")
            links.push({ rect: rectOf(shape), shape: hash(shape), does: does, where: does === "slide" ? slideNamed(mark) : mark })
        }
        if (/MediaShape$/.test(type)) {
            const file = read(shape, "PrivateTempFileURL", "") || read(shape, "MediaURL", "")
            if (file) media.push({ rect: rectOf(shape), shape: hash(shape), file: file, name: read(shape, "Name", ""), loop: read(shape, "Loop", false), mute: read(shape, "Mute", false), volume: read(shape, "VolumeDB", 0) })
        }
        if (!linkedText && "Text" in shape && read(shape, "String", "")) {
            const fields = read(shape, "Text", null)
            if (fields) for (const paragraph of fields) for (const portion of paragraph) if (read(portion, "TextPortionType", "") === "TextField" && "URL" in portion.TextField) linkedText = true
        }
    }
    const root = "AnimationNode" in page ? nodeOf(page.AnimationNode) : null
    // What is clicked to start a sequence of its own.
    const triggers = {}
    for (const shape of shapesOf(page)) triggers[hash(shape)] = rectOf(shape)
    const asked = JSON.stringify(root)
    for (const name in triggers) if (!asked.includes('"source":"' + name)) delete triggers[name]
    // The colour of the letters, for the effects that change one of a shape's colours but not the others, and what the layers of paragraphs call the shape.
    const inks = {}, layers = {}, texts = {}
    for (const shape of shapesOf(page)) {
        const name = hash(shape)
        if (!asked.includes('"' + name) || !read(shape, "String", "")) continue
        layers[shapeHash(shape)] = name
        const ink = Math.max(0, read(shape, "CharColor", 0))
        inks[name] = ink
        texts[name] = shape.String
        let line = 0
        for (const paragraph of shape.Text) {
            texts[name + "_" + line] = paragraph.String
            inks[name + "_" + line++] = Math.max(0, read(paragraph, "CharColor", ink))
        }
    }
    return { index: index, hash: hash(page), animation: root, inks: inks, layers: layers, texts: texts, dressed: clothesOf(root).length > 0, links: links, media: media, triggers: triggers, linkedText: linkedText, notes: notesOf(page) }
}

// What effects do to the text that only LibreOffice can draw: [{ target, name, value }].
function clothesOf(node, target) {
    if (!node) return []
    const own = node.target ?? target, given = node.to ?? node.values?.[node.values.length - 1]
    if (["CharFontName", "CharUnderline"].includes(node.attribute) && own && given !== undefined) return [{ target: own, name: node.attribute, value: given }]
    return (node.children ?? []).reduce((all, child) => all.concat(clothesOf(child, own)), [])
}
// Has the slide look as it does after all of these, until `undress`: in between it is drawn, and nothing else is done.
// What the texts were waits in shapes nobody sees, put behind the others of the slide.
let modified = false
export function dress({ index }) {
    const page = pageAt(index), shapes = {}, clothes = clothesOf(nodeOf(page.AnimationNode))
    for (const shape of shapesOf(page)) shapes[hash(shape)] = shape
    modified = document().isModified()
    for (const name of dressedIn(clothes)) {
        const kept = document().createInstance("com.sun.star.drawing.TextShape")
        page.add(kept)
        kept.Visible = false
        kept.copyText(shapes[name])
    }
    for (const { target, name, value } of clothes) {
        const [shape, paragraph] = target.split("_"), cursor = shapes[shape].createTextCursor()
        cursor.gotoStart(false)
        if (paragraph === undefined) cursor.gotoEnd(true)
        else {
            for (let line = Number(paragraph); line > 0; --line) cursor.gotoNextParagraph(false)
            cursor.gotoEndOfParagraph(true)
        }
        cursor[name] = name === "CharUnderline" ? typed("short", value) : value
    }
}
export function undress({ index }) {
    const page = pageAt(index), shapes = {}, names = dressedIn(clothesOf(nodeOf(page.AnimationNode)))
    for (const shape of shapesOf(page)) shapes[hash(shape)] = shape
    for (const name of names.reverse()) {
        const kept = page[page.Count - 1]
        shapes[name].copyText(kept)
        page.remove(kept)
    }
    if (!modified) document().setModified(false)
}
function dressedIn(clothes) { return Array.from(new Set(clothes.map(one => one.target.split("_")[0]))) }

function notesOf(page) {
    const notes = read(page, "NotesPage", null)
    if (!notes) return []
    for (const shape of notes) if (/presentation\.NotesShape$/.test(shape.ShapeType)) return read(shape, "IsEmptyPresentationObject", false) ? [] : paragraphsOf(shape)
    return []
}

// --- How it is shown ---

// "IsAutomatic" is LibreOffice's name for never going on by itself.
const settingNames = {
    all: "IsShowAll", first: "FirstPage", custom: "CustomShow", manual: "IsAutomatic", endless: "IsEndless", pause: "Pause", fullScreen: "IsFullScreen", pointer: "IsMouseVisible",
    pen: "UsePen", clickChanges: "IsTransitionOnClick", animations: "AllowAnimations", onTop: "IsAlwaysOnTop", logo: "IsShowLogo", display: "Display",
}
export function settings() {
    const presentation = document().Presentation, made = {}
    for (const name in settingNames) {
        const value = read(presentation, settingNames[name], null)
        if (value !== null) made[name] = value
    }
    return made
}
export function setSettings({ values, title }) {
    const given = {}
    for (const name in values) given[settingNames[name]] = values[name]
    undoable(title, () => change(document().Presentation, given, title))
}

export function customShows() { return showsNow().map(([name, ...slides]) => ({ name: name, slides: slides.map(indexOf) })) }
function showsNow() {
    // By their names: the list of them cannot be gone through.
    const all = document().CustomPresentations
    return all.ElementNames.map(name => [name, ...all.getByName(name)])
}
// Makes, changes, or with no slides removes one. `was` is its name until now, empty for a new one.
export function setCustomShow({ was, name, slides, title }) {
    const before = showsNow(), after = before.filter(show => show[0] !== was && show[0] !== name), at = before.findIndex(show => show[0] === (was || name))
    if (slides) after.splice(at < 0 ? after.length : at, 0, [name, ...slides.map(pageAt)])
    const all = document().CustomPresentations
    for (const show of before) all.removeByName(show[0])
    for (const [name, ...slides] of after) {
        const show = all.createInstance()
        slides.forEach((slide, at) => show.insertByIndex(at, slide))
        all.insertByName(name, show)
    }
    step(title, [[document(), "CustomPresentations", before]], [[document(), "CustomPresentations", after]])
}

// What the commands about the show follow.
export function about() {
    const hidden = []
    for (const page of pages()) hidden.push(!read(page, "Visible", true))
    return { settings: settings(), shows: customShows(), hidden: hidden }
}
export function shapes({ index }) { return pageAt(index).Count }
export function titles() { return Array.from(pages()).map(titleOf) }

// How long each slide stays by itself, in seconds: { index: seconds }, or null for until a click.
export function setTimes({ times, title }) {
    undoable(title, () => {
        for (const index in times) {
            const seconds = times[index]
            change(pageAt(Number(index)), seconds === null ? { Change: 0 } : { Change: 1, HighResDuration: seconds }, title)
        }
    })
}
export function setHidden({ slides, hidden, title }) { undoable(title, () => { for (const index of slides) change(pageAt(index), { Visible: !hidden }, title) }) }

// What was drawn on the slides during a show, as lines on them: [{ slide, color: "#rrggbb", width, points: [[x, y]…] }], in parts of the slide.
export function keepDrawings({ drawings, title }) {
    const undo = [], redo = []
    for (const drawing of drawings) {
        const page = pageAt(drawing.slide)
        const at = drawing.points.map(p => ({ X: p[0] * page.Width, Y: p[1] * page.Height }))
        // A dot is a line that goes nowhere: LibreOffice wants it to go somewhere.
        if (at.length === 1) at.push({ X: at[0].X + 1, Y: at[0].Y })
        const shape = document().createInstance("com.sun.star.drawing.OpenBezierShape")
        page.add(shape)
        const line = rounded(at)
        shape.PolyPolygonBezier = struct("drawing.PolyPolygonBezierCoords", { Coordinates: [line.map(p => struct("awt.Point", { X: Math.round(p.X), Y: Math.round(p.Y) }))], Flags: [line.map((p, i) => i % 3 ? "CONTROL" : "NORMAL")] })
        Object.assign(shape, { LineColor: parseInt(drawing.color.slice(1), 16), LineWidth: Math.round(drawing.width * page.Width), LineCap: "ROUND", LineJoint: "ROUND", FillStyle: "NONE" })
        undo.unshift([page, "remove", [shape]])
        redo.push([page, "add", [shape]])
    }
    // LibreOffice puts a shape added this way in no step of its own.
    step(title, undo, redo)
}
// The same curve the show draws through the points, as cubic Béziers.
function rounded(at) {
    const between = (a, b, part) => ({ X: a.X + (b.X - a.X) * part, Y: a.Y + (b.Y - a.Y) * part })
    if (at.length === 2) return [at[0], between(at[0], at[1], 1 / 3), between(at[0], at[1], 2 / 3), at[1]]
    const made = [at[0]]
    for (let i = 1; i < at.length - 1; ++i) {
        const from = made[made.length - 1], to = i === at.length - 2 ? at[i + 1] : between(at[i], at[i + 1], 0.5)
        made.push(between(from, at[i], 2 / 3), between(to, at[i], 2 / 3), to)
    }
    return made
}
