// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What moves on a slide: its effects, in order.
//
// LibreOffice keeps them as a tree (SMIL): the slide's AnimationNode holds a main sequence, of clicks, of groups that
// follow each other, of effects; and one more sequence for each object that starts some when it is clicked. Here a
// tree is a list of sequences { trigger, effects }, an effect is what `effectOf` reads. A change copies the effects,
// changes the copies and builds the tree anew around them, so the old one stays whole for Undo.
import { document, controller, service, typed, same, hold, step, hash, read, partsOf, countParts } from "uno.mjs"

const Node = { PAR: 1, SEQ: 2, ITERATE: 3, ANIMATE: 4, SET: 5, MOTION: 6, COLOR: 7, TRANSFORM: 8, FILTER: 9, AUDIO: 10, COMMAND: 11 }
const Role = { click: 1, with: 2, after: 3, MAIN: 4, OBJECT: 6 }
const triggers = { 1: "click", 2: "with", 3: "after" }
const classes = ["", "entrance", "exit", "emphasis", "path", "object", "media"]
const Part = { WHOLE: 0, BACKGROUND: 1, TEXT: 2 }
const Trigger = { END_EVENT: 4, ON_CLICK: 5, ON_NEXT: 9 }
const HOLD = 3, REMOVE = 1, STOP_AUDIO = 5
const levels = 5

const double = value => typed("double", value)
const short = value => typed("short", value)
const event = (trigger, source) => ({ __type: "com.sun.star.animations.Event", Trigger: trigger, Source: source ?? null, Repeat: 0 })
const make = name => service("com.sun.star.animations." + name)

// ---- What LibreOffice comes with

export function settings(path) {
    const provider = service("com.sun.star.configuration.ConfigurationProvider")
    return provider.createInstanceWithArguments("com.sun.star.configuration.ConfigurationAccess",
        typed("[]any", [{ __type: "com.sun.star.beans.PropertyValue", Name: "nodepath", Value: path }]))
}
export function labels(kind) {
    const names = settings("/org.openoffice.Office.UI.Effects/UserInterface/" + kind), out = {}
    for (const name of names.ElementNames) out[name] = names.getByName(name).getByName("Label") ?? name
    return out
}
// The nodes of the files LibreOffice describes effects or transitions in.
export function described(files) {
    const expander = bridge.context().getValueByName("/singletons/com.sun.star.util.theMacroExpander"), nodes = []
    for (const file of settings("/org.openoffice.Office.Impress/Misc").getByName(files)) {
        const filter = service("com.sun.star.comp.Xmloff.AnimationsImport")
        const url = expander.expandMacros(file.replace("vnd.sun.star.expand:", ""))
        filter.parseStream({ __type: "com.sun.star.xml.sax.InputSource", sSystemId: url, aInputStream: service("com.sun.star.ucb.SimpleFileAccess").openFileRead(url) })
        // Not one of the interfaces the filter says it has.
        const supplier = service("com.sun.star.reflection.CoreReflection").forName("com.sun.star.animations.XAnimationNodeSupplier")
        nodes.push(...supplier.getMethod("getAnimationNode").invoke(filter, []))
    }
    return nodes
}

let library = null
// { id: { name, class, properties, textOnly, variants: { subType: node }, standard: subType, duration, path } }
function effectLibrary() {
    if (library) return library
    library = {}
    const names = labels("Effects")
    for (const click of described("EffectFiles")) for (const group of click) for (const node of group) {
        const user = userOf(node), id = user["preset-id"]
        if (!id) continue
        const known = library[id] ?? (library[id] = {
            name: names[id] ?? id, class: classes[user["preset-class"]] ?? "", textOnly: "text-only" in user,
            properties: (user["preset-property"] ?? "").split(";").filter(p => p), variants: {}, standard: user["preset-sub-type"] ?? "", node: node
        })
        known.variants[user["preset-sub-type"] ?? ""] = hold(node)
    }
    for (const id in library) {
        const { duration, children } = timesOf(library[id].node)
        library[id].duration = duration
        library[id].path = children.find(child => child.Type === Node.MOTION)?.Path ?? ""
        delete library[id].node
    }
    return library
}

// { classes: [{ id, categories: [{ name, effects }] }], effects: { id: { name, class, variants: [{ id, name }], duration, path… } }, sounds: [{ name, url }] }
export function presets() {
    const names = labels("Properties"), all = effectLibrary(), effects = {}
    for (const id in all) effects[id] = describePreset(id, names)
    const groups = settings("/org.openoffice.Office.UI.Effects/Presets")
    return {
        classes: [["entrance", "Entrance"], ["emphasis", "Emphasis"], ["exit", "Exit"], ["path", "MotionPaths"], ["media", "Misc"]].map(([id, name]) => ({
            id: id, categories: [...groups.getByName(name).ElementNames].map(category => {
                const group = groups.getByName(name).getByName(category)
                return { id: category, name: group.getByName("Label"), effects: [...group.getByName("Effects")].filter(effect => effect in all) }
            }).filter(category => category.effects.length)
        })),
        effects: effects, sounds: sounds()
    }
}
function describePreset(id, names) {
    const known = effectLibrary()[id], variants = Object.keys(known.variants)
    return {
        name: known.name, class: known.class, textOnly: known.textOnly, duration: known.duration, path: known.path, standard: known.standard,
        option: optionOf(known.properties), smooth: known.properties.includes("Accelerate"), reverses: known.properties.includes("AutoReverse"),
        variants: variants.length > 1 ? variants.map(variant => ({ id: variant, name: names[variant] ?? variant })) : []
    }
}

// The sounds LibreOffice comes with.
export function sounds() {
    const files = service("com.sun.star.ucb.SimpleFileAccess"), paths = settings("/org.openoffice.Office.Paths/Paths/Gallery").getByName("InternalPaths").ElementNames
    const expand = service("com.sun.star.util.PathSubstitution")
    for (const path of paths) {
        const folder = expand.substituteVariables(path, false) + "/sounds"
        if (!files.exists(folder)) continue
        return files.getFolderContents(folder, false).filter(file => /\.(wav|ogg|mp3|flac)$/i.test(file)).sort().map(file => ({ name: decodeURIComponent(file.split("/").pop().replace(/\.[^.]+$/, "")), url: file }))
    }
    return []
}

// ---- Reading

function userOf(node) {
    const user = {}
    for (const entry of node.UserData ?? []) user[entry.Name] = entry.Value
    return user
}
const shorts = ["node-type", "preset-class"]
function setUser(node, values) {
    const user = Object.assign(userOf(node), values)
    node.UserData = typed("[]com.sun.star.beans.NamedValue", Object.keys(user).filter(name => user[name] !== undefined)
        .map(name => ({ __type: "com.sun.star.beans.NamedValue", Name: name, Value: shorts.includes(name) ? short(user[name]) : user[name] })))
}
const number = (value, otherwise) => typeof value === "number" ? value : otherwise
const moves = child => child.Type !== Node.AUDIO && child.Type !== Node.COMMAND
function timesOf(node) {
    const children = partsOf(node)
    return { children: children, duration: Math.max(0, ...children.filter(moves).map(child => number(child.Begin, 0) + number(child.Duration, 0))) }
}

function effectOf(node) {
    const user = userOf(node)
    if (user["node-type"] === undefined) return null
    const { children, duration } = timesOf(node)
    const effect = {
        node: node, children: children, user: user, duration: duration, begin: number(node.Begin, 0), role: user["node-type"], group: user["group-id"] ?? -1,
        iterate: node.Type === Node.ITERATE ? node.IterateType : 0, interval: node.Type === Node.ITERATE ? node.IterateInterval : 0,
        audio: children.find(child => child.Type === Node.AUDIO) ?? null, stops: children.some(child => child.Type === Node.COMMAND && child.Command === STOP_AUDIO), after: null
    }
    const holder = node.Type === Node.ITERATE ? node : children.find(child => typeof read(child, "Target", 0) === "object")
    const target = holder?.Target ?? null
    effect.shape = target?.__type ? target.Shape : target
    effect.paragraph = target?.__type ? target.Paragraph : -1
    effect.part = holder ? read(holder, "SubItem", Part.WHOLE) : Part.WHOLE
    return effect
}

function treeOf(page) {
    const tree = { page: page, before: [...page.AnimationNode], sequences: [], others: [] }
    let main = null
    for (const root of tree.before) {
        const role = userOf(root)["node-type"]
        if (role !== Role.MAIN && role !== Role.OBJECT) {
            tree.others.push(root)
            continue
        }
        const sequence = { trigger: null, effects: [] }
        for (const click of root) {
            const begin = click.Begin
            if (role === Role.OBJECT && begin?.Trigger === Trigger.ON_CLICK) sequence.trigger = sequence.trigger ?? begin.Source
            for (const group of click) for (const node of group) {
                if (node.Type === Node.PAR || node.Type === Node.ITERATE) {
                    const effect = effectOf(node)
                    if (effect) sequence.effects.push(effect)
                    continue
                }
                // What becomes of an object when its effect has ended.
                const master = userOf(node)["master-element"], effect = master && sequence.effects.find(e => same(e.node, master))
                if (!effect) continue
                effect.after = node.Type === Node.COLOR ? { does: "dim", color: number(node.To, 0) } : { does: same(node.Parent, master.Parent) ? "hide" : "hideNext" }
            }
        }
        if (role === Role.MAIN) main = main ?? sequence
        else if (sequence.trigger && sequence.effects.length) tree.sequences.push(sequence)
    }
    tree.sequences.unshift(main ?? { trigger: null, effects: [] })
    return tree
}
const allOf = tree => tree.sequences.reduce((all, sequence) => all.concat(sequence.effects), [])

// ---- Building

function targetOf(effect) { return effect.paragraph < 0 ? effect.shape : { __type: "com.sun.star.presentation.ParagraphTarget", Shape: effect.shape, Paragraph: effect.paragraph } }
function aim(effect, shape, paragraph, part) {
    Object.assign(effect, { shape: shape, paragraph: paragraph, part: part })
    const target = targetOf(effect)
    if ("initialize" in effect.node) return effect.node.initialize([target])
    for (const holder of effect.node.Type === Node.ITERATE ? [effect.node] : effect.children) {
        if ("Target" in holder) holder.Target = target
        if ("SubItem" in holder) holder.SubItem = short(part)
    }
}
function setRole(effect, role) {
    effect.role = role
    setUser(effect.node, { "node-type": role })
}
function setGroup(effect, group) {
    effect.group = group
    setUser(effect.node, { "group-id": group < 0 ? undefined : group })
}
function setBegin(effect, seconds) {
    effect.begin = seconds
    effect.node.Begin = double(seconds)
}
function setDuration(effect, seconds) {
    if (!effect.duration || seconds <= 0) return
    const scale = seconds / effect.duration
    for (const child of effect.children) {
        if (number(child.Begin, 0)) child.Begin = double(child.Begin * scale)
        if (number(child.Duration, 0)) child.Duration = double(child.Duration * scale)
    }
    if (effect.interval) setInterval(effect, effect.interval * scale)
    effect.duration = seconds
}
function setInterval(effect, seconds) {
    effect.interval = seconds
    effect.node.IterateInterval = double(seconds)
}
const kept = ["Begin", "Duration", "End", "EndSync", "RepeatCount", "RepeatDuration", "Fill", "FillDefault", "Restart", "RestartDefault", "Acceleration", "Decelerate", "AutoReverse", "UserData"]
// All at once, by word or by letter: another kind of node.
function setIterate(effect, iterate) {
    if (iterate === effect.iterate) return
    if (!iterate !== !effect.iterate) {
        const node = make(iterate ? "IterateContainer" : "ParallelTimeContainer"), old = effect.node, user = effect.user
        for (const child of effect.children) {
            old.removeChild(child)
            node.appendChild(child)
        }
        for (const name of kept) if (old[name] !== null) node[name] = name === "UserData" ? [] : old[name]
        effect.node = node
        setUser(node, Object.assign({}, user, { "node-type": effect.role, "group-id": effect.group < 0 ? undefined : effect.group }))
        if (iterate) for (const child of effect.children) if ("Target" in child) child.Target = null
        aim(effect, effect.shape, effect.paragraph, effect.part)
    }
    effect.iterate = iterate
    if (iterate) effect.node.IterateType = short(iterate)
    if (iterate && !effect.interval) setInterval(effect, effect.duration * 0.1)
}
function setSound(effect, url) {
    for (const child of effect.children.filter(child => child.Type === Node.AUDIO || (child.Type === Node.COMMAND && child.Command === STOP_AUDIO))) effect.node.removeChild(child)
    effect.audio = null
    effect.stops = url === "stop"
    if (effect.stops) {
        const command = make("Command")
        command.Command = short(STOP_AUDIO)
        effect.node.appendChild(command)
    } else if (url) {
        effect.audio = make("Audio")
        effect.audio.Source = url
        effect.audio.Volume = double(1)
        effect.node.appendChild(effect.audio)
    }
    effect.children = [...effect.node]
}

function copyOf(effect) {
    const copy = effectOf(effect.node.createClone())
    copy.after = effect.after && Object.assign({}, effect.after)
    copy.id = effect.id
    return copy
}

// How long an effect takes, all its words, letters and repeats together.
function wholeOf(effect) {
    let whole = effect.duration
    const repeats = effect.node.RepeatCount
    if (typeof repeats === "number") whole *= repeats
    if (!effect.iterate) return whole
    const lines = paragraphsOf(effect.shape).filter((_, i) => effect.paragraph < 0 || i === effect.paragraph)
    const parts = lines.reduce((sum, line) => sum + countParts(line.text, effect.iterate), 0)
    return whole + Math.max(0, parts - 1) * effect.interval + (effect.part === Part.WHOLE ? effect.duration : 0)
}

function container(begin) {
    const node = make("ParallelTimeContainer")
    node.Begin = begin
    return node
}
function afterNode(effect) {
    const node = make(effect.after.does === "dim" ? "AnimateColor" : "AnimateSet")
    node.Begin = effect.after.does === "hide" ? event(Trigger.END_EVENT, effect.node) : double(0)
    node.To = effect.after.does === "dim" ? effect.after.color : false
    node.AttributeName = effect.after.does === "dim" ? "DimColor" : "Visibility"
    node.Duration = double(0.001)
    node.Fill = short(HOLD)
    node.Target = targetOf(effect)
    setUser(node, { "master-element": effect.node })
    return node
}
function sequenceNode(sequence) {
    const root = make("SequenceTimeContainer"), { trigger, effects } = sequence
    setUser(root, { "node-type": trigger ? Role.OBJECT : Role.MAIN })
    if (trigger) root.Restart = short(2) // when it is not running
    // An empty one never ends otherwise.
    if (!effects.length) root.Duration = double(0)
    const clicks = []
    let click = null, group = null, begin = 0, longest = 0
    effects.forEach((effect, i) => {
        if (!click || effect.role === Role.click) {
            click = container(i === 0 && effect.role !== Role.click ? double(0) : trigger ? event(Trigger.ON_CLICK, trigger) : event(Trigger.ON_NEXT))
            root.appendChild(click)
            clicks.push({ node: click, groups: [] })
            group = null
            begin = longest = 0
        }
        if (!group || effect.role !== Role.with) {
            begin += longest
            longest = 0
            group = container(double(begin))
            click.appendChild(group)
            clicks[clicks.length - 1].groups.push(group)
        }
        group.appendChild(effect.node)
        effect.place = [clicks.length - 1, clicks[clicks.length - 1].groups.length - 1, group]
        longest = Math.max(longest, effect.begin + wholeOf(effect))
    })
    for (const effect of effects.filter(effect => effect.after)) {
        const node = afterNode(effect), [at, turn, own] = effect.place
        if (effect.after.does === "hide") {
            own.insertAfter(node, effect.node)
            continue
        }
        let next = clicks[at].groups[turn + 1] ?? clicks[at + 1]?.groups[0]
        if (!next) {
            const last = container(event(Trigger.ON_NEXT))
            root.appendChild(last)
            next = container(double(0))
            last.appendChild(next)
            clicks.push({ node: last, groups: [next] })
        }
        next.appendChild(node)
    }
    return root
}

// Changes the slide shown: `what(tree, picked)` on copies of its effects, and says which are to be selected after.
function edit(title, ids, what) {
    const tree = treeOf(controller().CurrentPage)
    allOf(tree).forEach((effect, i) => effect.id = i)
    for (const sequence of tree.sequences) sequence.effects = sequence.effects.map(copyOf)
    const picked = (ids ?? []).map(id => allOf(tree).find(effect => effect.id === id)).filter(effect => effect)
    const selected = what(tree, picked) ?? picked
    tree.sequences = tree.sequences.filter((sequence, i) => i === 0 || sequence.effects.length)
    const after = [...tree.sequences.map(sequenceNode), ...tree.others], root = tree.page.AnimationNode, changed = [document(), "setModified", [true]]
    for (const node of tree.before) root.removeChild(node)
    for (const node of after) root.appendChild(node)
    document().setModified(true)
    step(title ?? "", [[tree.page, "AnimationNode", tree.before], changed], [[tree.page, "AnimationNode", after], changed])
    return describeAll(tree, selected.map(effect => allOf(tree).indexOf(effect)).filter(id => id >= 0))
}

// ---- Texts

let texts = {}
function paragraphsOf(shape) {
    const key = hash(shape)
    if (texts[key]) return texts[key]
    const found = []
    if ("createEnumeration" in shape && "String" in shape) for (const paragraph of shape) found.push({ text: read(paragraph, "String", ""), depth: read(paragraph, "NumberingLevel", 0) })
    return texts[key] = found.some(line => line.text) ? found : []
}
// How the paragraphs of a text come: { level, form, auto, reverse }; level -1 is the object as one, 0 all at once, 1… each of that level.
function groupOf(effects) {
    const flags = Array(levels).fill(0), out = { level: -1, form: false, auto: -1, reverse: false }
    let last = -1
    for (const effect of effects) {
        if (effect.paragraph < 0) {
            out.form = effect.part !== Part.TEXT
            continue
        }
        if (last >= 0) out.reverse = last > effect.paragraph
        last = effect.paragraph
        const depth = paragraphsOf(effect.shape)[effect.paragraph]?.depth ?? 0
        if (depth >= levels) continue
        flags[depth] = flags[depth] === 0 || flags[depth] === effect.role ? effect.role : -1
        if (effect.role === Role.after) out.auto = effect.begin
        out.level = levels
        while (out.level > 0 && flags[out.level - 1] <= 0) --out.level
    }
    while (out.level > 0 && flags[out.level - 1] === Role.with) --out.level
    return out
}
function regroup(tree, effect, wanted) {
    const sequence = tree.sequences.find(sequence => sequence.effects.includes(effect))
    if (!sequence) return []
    const members = effect.group < 0 ? [effect] : sequence.effects.filter(other => other.group === effect.group && same(other.shape, effect.shape))
    const want = Object.assign(groupOf(members), effect.group < 0 ? { form: true } : {}, wanted)
    const first = members.reduce((least, member) => sequence.effects.indexOf(member) < sequence.effects.indexOf(least) ? member : least)
    const at = sequence.effects.indexOf(first), base = members.find(member => member.paragraph < 0) ?? first
    const lines = paragraphsOf(effect.shape).map((line, i) => ({ index: i, depth: line.depth, text: line.text })).filter(line => line.text)
    if (want.reverse) lines.reverse()
    const made = []
    const add = (paragraph, part, role, begin, from) => {
        const next = from ? copyOf(from) : copyOf(base)
        aim(next, effect.shape, paragraph, part)
        setRole(next, role)
        setBegin(next, begin)
        made.push(next)
        return next
    }
    const role = first.role, begin = first.begin
    if (want.level < 0 || !lines.length) {
        add(-1, want.form ? Part.WHOLE : Part.TEXT, role, begin)
        setGroup(made[0], want.form ? -1 : freeGroup(tree))
    } else {
        const group = effect.group < 0 ? freeGroup(tree) : effect.group
        if (want.form) add(-1, Part.BACKGROUND, role, begin)
        for (const line of lines) {
            const starts = line.depth < want.level, opening = want.level === 0 && !made.length
            // A paragraph keeps what was changed of it alone.
            add(line.index, Part.TEXT, opening ? role : !starts ? Role.with : want.auto < 0 ? Role.click : Role.after,
                opening ? begin : starts && want.auto >= 0 ? want.auto : 0, members.find(member => member.paragraph === line.index))
        }
        for (const next of made) setGroup(next, group)
    }
    sequence.effects.splice(at, 0, ...made)
    sequence.effects = sequence.effects.filter(other => !members.includes(other))
    return made
}
function freeGroup(tree) {
    let group = 0
    while (allOf(tree).some(effect => effect.group === group)) ++group
    return group
}

// ---- The one thing an effect has of its own: a colour, a size, an angle…

const kinds = { Color1: "color", Color2: "color", Color: "color", FillColor: "color", LineColor: "color", CharColor: "color", CharHeight: "scale", FontStyle: "font", CharDecoration: "style", Rotate: "angle", Transparency: "transparency", Scale: "size" }
function optionOf(properties) { return kinds[properties[0]] ? { kind: kinds[properties[0]], property: properties[0], second: properties.includes("Color2") } : null }
const colored = child => child.Type === Node.COLOR || ((child.Type === Node.SET || child.Type === Node.ANIMATE) && ["FillColor", "LineColor", "CharColor"].includes(child.AttributeName))
const attribute = (effect, name) => effect.children.filter(child => (child.Type === Node.SET || child.Type === Node.ANIMATE) && child.AttributeName === name)
const transform = (effect, kind) => effect.children.filter(child => child.Type === Node.TRANSFORM && child.TransformType === kind)
function colorAt(effect, index) {
    for (const child of effect.children.filter(colored)) {
        const values = child.Values ?? []
        const value = values.length ? values[index] : index ? child.To : child.From
        if (typeof value === "number") return value
    }
    return null
}
function setColor(effect, index, color) {
    for (const child of effect.children.filter(colored)) {
        const values = [...child.Values ?? []]
        if (values.length > index) {
            values[index] = color
            child.Values = values
        } else if (index ? child.To !== null : child.From !== null) child[index ? "To" : "From"] = color
    }
}
function readOption(effect, option) {
    switch (option.kind) {
    case "color": return option.property === "Color1" ? [colorAt(effect, 0), colorAt(effect, 1)] : colorAt(effect, 1)
    case "scale": return attribute(effect, "CharHeight")[0]?.To ?? 1
    case "font": return attribute(effect, "CharFontName")[0]?.To ?? ""
    case "style": return { bold: attribute(effect, "CharWeight")[0]?.To > 100, italic: attribute(effect, "CharPosture")[0]?.To === "ITALIC", underline: (attribute(effect, "CharUnderline")[0]?.To ?? 0) > 0 }
    case "angle": return transform(effect, 2)[0]?.By ?? 0
    case "transparency": return 1 - (attribute(effect, "Opacity")[0]?.To ?? 1)
    case "size": {
        const by = transform(effect, 1)[0]?.By
        return by ? [by.First, by.Second] : null
    }
    }
}
function writeOption(effect, option, value) {
    switch (option.kind) {
    case "color":
        if (!Array.isArray(value)) return setColor(effect, 1, value)
        return value.forEach((color, i) => { if (color !== null) setColor(effect, i, color) })
    case "scale": for (const child of attribute(effect, "CharHeight")) child.To = double(value); return
    case "font": for (const child of attribute(effect, "CharFontName")) child.To = value; return
    case "style":
        for (const child of attribute(effect, "CharWeight")) child.To = typed("float", value.bold ? 150 : 100)
        for (const child of attribute(effect, "CharPosture")) child.To = typed("com.sun.star.awt.FontSlant", value.italic ? 2 : 0)
        for (const child of attribute(effect, "CharUnderline")) child.To = short(value.underline ? 1 : 0)
        return
    case "angle": for (const child of transform(effect, 2)) child.By = double(value); return
    case "transparency": for (const child of attribute(effect, "Opacity")) child.To = double(1 - value); return
    case "size": for (const child of transform(effect, 1)) child.By = { __type: "com.sun.star.animations.ValuePair", First: double(value[0]), Second: double(value[1]) }; return
    }
}

// ---- For the window

function soundOf(effect) {
    const source = effect.audio?.Source
    return effect.stops ? "stop" : !source ? "" : typeof source === "string" ? source : read(source, "URL", "")
}
function repeatOf(node) {
    const count = node.RepeatCount
    if (typeof count === "number") return count
    return count === "INDEFINITE" ? node.End?.Trigger === Trigger.ON_NEXT ? "click" : "slide" : 1
}
// An object by its place on the slide: what else it could be told by does not last.
function describeShape(shape) {
    const lines = paragraphsOf(shape), page = [...controller().CurrentPage]
    const box = shape.BoundRect
    const framed = shape.ShapeType === "com.sun.star.drawing.CustomShape" || read(shape, "FillStyle", "NONE") !== "NONE" || read(shape, "LineStyle", "NONE") !== "NONE"
    return { shape: page.findIndex(one => same(one, shape)), rect: [box.X, box.Y, box.Width, box.Height], name: shape.Name, kind: shape.ShapeType.split(".").pop(), framed: framed, text: lines.find(line => line.text)?.text.trim().slice(0, 80) ?? "" }
}
function describe(effect, sequence, click) {
    const id = effect.user["preset-id"] ?? "", known = effectLibrary()[id], shape = describeShape(effect.shape), user = userOf(effect.node)
    const option = known ? optionOf(known.properties) : null, lines = paragraphsOf(effect.shape)
    const members = effect.group < 0 ? null : sequence.effects.filter(other => other.group === effect.group && same(other.shape, effect.shape))
    return Object.assign(shape, {
        node: hash(effect.node), text: effect.paragraph < 0 ? shape.text : lines[effect.paragraph]?.text.trim().slice(0, 80) ?? "", paragraph: effect.paragraph, part: effect.part,
        effect: id, title: known?.name ?? id, class: classes[effect.user["preset-class"]] || "entrance", variant: user["preset-sub-type"] ?? "",
        trigger: triggers[effect.role] ?? "click", click: click, delay: effect.begin, duration: effect.duration, whole: wholeOf(effect),
        repeat: repeatOf(effect.node), rewind: effect.node.Fill === REMOVE, smoothStart: effect.node.Acceleration > 0, smoothEnd: effect.node.Decelerate > 0, reverse: effect.node.AutoReverse,
        sound: soundOf(effect), after: effect.after ?? { does: "" }, iterate: effect.iterate, interval: effect.duration ? effect.interval / effect.duration : 0,
        object: sequence.trigger ? describeShape(sequence.trigger) : null, option: option ? Object.assign({ value: readOption(effect, option) }, option) : null,
        path: effect.children.find(child => child.Type === Node.MOTION)?.Path ?? "",
        lines: lines.length, depth: lines.length ? Math.min(levels, Math.max(...lines.map(line => line.depth)) + 1) : 0, group: members ? groupOf(members) : { level: -1, form: true, auto: -1, reverse: false }
    })
}
function describeAll(tree, selected) {
    texts = {}
    const effects = []
    tree.sequences.forEach((sequence, s) => {
        let click = 0
        for (const effect of sequence.effects) {
            if (effect.role === Role.click) ++click
            effects.push(Object.assign(describe(effect, sequence, sequence.trigger ? 1 : click), { id: effects.length, sequence: s }))
        }
    })
    return { slide: hash(tree.page), effects: effects, selected: selected }
}

// The shapes selected, or the paragraphs of a text: [{ shape, paragraph }].
function selection() {
    const held = controller().Selection
    if (!held) return []
    if (typeof held.getCount === "function" && !("String" in held)) return [...held].filter(shape => shape && "ShapeType" in shape).map(shape => ({ shape: shape, paragraph: -1 }))
    if (!("Text" in held)) return []
    const shape = held.Text, found = []
    if (!shape || !("ShapeType" in shape)) return []
    let index = 0
    for (const paragraph of shape) {
        const begins = shape.compareRegionStarts(paragraph, held.End) >= 0, ends = shape.compareRegionEnds(held.Start, paragraph) >= 0
        if (begins && ends && paragraph.String) found.push({ shape: shape, paragraph: index })
        ++index
    }
    return found.length && !same(held.Start, held.End) && held.String ? found : [{ shape: shape, paragraph: -1 }]
}

// { slide, size (in 1/100 mm), effects: […], objects: [{ shape, rect, name, kind, framed (it has a fill or an outline), text }],
//   held: the objects selected, selected: the ids of their effects, targets: how many things an effect would go to }
export function effects() {
    const tree = treeOf(controller().CurrentPage), held = selection()
    const answer = describeAll(tree, [])
    answer.size = [tree.page.Width, tree.page.Height]
    answer.objects = [...tree.page].map(describeShape)
    answer.held = held.map(target => [...tree.page].findIndex(shape => same(shape, target.shape)))
    answer.selected = answer.effects.filter(effect => answer.held.includes(effect.shape)).map(effect => effect.id)
    answer.targets = held.length
    answer.hasText = held.some(target => paragraphsOf(target.shape).length)
    return answer
}

// Selects on the slide the objects of these effects.
export function select({ ids }) {
    const effects = allOf(treeOf(controller().CurrentPage)), shapes = service("com.sun.star.drawing.ShapeCollection")
    for (const id of ids) if (effects[id]?.shape) shapes.add(effects[id].shape)
    controller().select(shapes.Count ? shapes : null)
}

// ---- Changing

function fresh(id, variant) {
    const known = effectLibrary()[id]
    const effect = effectOf((known.variants[variant ?? known.standard] ?? Object.values(known.variants)[0]).createClone())
    setUser(effect.node, { "text-only": undefined, "preset-property": undefined })
    effect.known = known
    return effect
}
// Text alone, with neither fill nor outline: what comes one paragraph at a time by itself.
function isList(shape) { return shape.ShapeType === "com.sun.star.presentation.OutlinerShape" && read(shape, "FillStyle", "NONE") === "NONE" && read(shape, "LineStyle", "NONE") === "NONE" && paragraphsOf(shape).filter(line => line.text).length > 1 }

// An effect on what is selected, or on `shape`.
export function add({ effect, variant, path, title, shape, trigger }) {
    const page = controller().CurrentPage
    const targets = shape !== undefined ? [{ shape: page[shape], paragraph: -1 }] : selection()
    if (!targets.length) return effects()
    const answer = edit(title, [], tree => {
        const main = tree.sequences[0], made = []
        targets.forEach((target, i) => {
            const next = path ? along(path, effect) : fresh(effect, variant)
            aim(next, target.shape, target.paragraph, target.paragraph >= 0 || next.known?.textOnly ? Part.TEXT : Part.WHOLE)
            setRole(next, i ? Role.with : Role[trigger ?? "click"])
            main.effects.push(next)
            made.push(...targets.length === 1 && target.paragraph < 0 && !path && isList(target.shape) ? regroup(tree, next, { level: 1, form: false }) : [next])
        })
        return made
    })
    return answer
}
// One along a path of its own.
function along(path, id) {
    const node = make("ParallelTimeContainer"), motion = make("AnimateMotion")
    motion.Duration = double(2)
    motion.Fill = short(HOLD)
    motion.Path = path
    node.appendChild(motion)
    node.Begin = double(0)
    node.Fill = short(HOLD)
    node.Acceleration = double(0.5)
    node.Decelerate = double(0.5)
    setUser(node, { "node-type": Role.click, "preset-class": 4, "preset-id": id ?? "libo-motionpath-freeform-line" })
    return effectOf(node)
}

// Another effect in the place of these, with what they had but its own time.
export function replace({ ids, effect, variant, path, title }) {
    return edit(title, ids, (tree, picked) => picked.map(old => {
        const next = path ? along(path, effect) : fresh(effect, variant), sequence = tree.sequences.find(sequence => sequence.effects.includes(old))
        take(next, old)
        sequence.effects[sequence.effects.indexOf(old)] = next
        return next
    }))
}
function take(next, old) {
    setRole(next, old.role)
    setGroup(next, old.group)
    if (old.iterate && next.node.Type !== Node.ITERATE) {
        setIterate(next, old.iterate)
        setInterval(next, old.interval)
    }
    aim(next, old.shape, old.paragraph, next.known?.textOnly ? Part.TEXT : old.part)
    setBegin(next, old.begin)
    next.node.Fill = short(old.node.Fill)
    if (old.audio || old.stops) setSound(next, soundOf(old))
    next.after = old.after
}

export function remove({ ids, title }) {
    return edit(title, ids, (tree, picked) => {
        for (const sequence of tree.sequences) sequence.effects = sequence.effects.filter(effect => !picked.includes(effect))
        return []
    })
}

// These before the effect `before` of the same sequence, or at the end of `sequence`.
export function move({ ids, before, sequence, title }) {
    return edit(title, ids, (tree, picked) => {
        const all = allOf(tree), next = all.find(effect => effect.id === before)
        const into = next ? tree.sequences.find(one => one.effects.includes(next)) : tree.sequences[sequence ?? 0]
        let anchor = next
        while (anchor && picked.includes(anchor)) anchor = into.effects[into.effects.indexOf(anchor) + 1]
        for (const one of tree.sequences) one.effects = one.effects.filter(effect => !picked.includes(effect))
        into.effects.splice(anchor ? into.effects.indexOf(anchor) : into.effects.length, 0, ...picked)
    })
}

// { trigger, delay, duration, repeat (a number, "click": until the next, "slide": until its end), rewind, smoothStart, smoothEnd, reverse, variant, option, sound, after, iterate, interval,
// object (the one whose click starts it, by its place; -1 for none), path, group }: any of them.
export function set({ ids, values, title }) {
    return edit(title, ids, (tree, picked) => {
        picked = picked.map(effect => {
            if (!("variant" in values) || values.variant === effect.user["preset-sub-type"] || !effectLibrary()[effect.user["preset-id"]]) return effect
            const next = fresh(effect.user["preset-id"], values.variant), sequence = tree.sequences.find(sequence => sequence.effects.includes(effect))
            take(next, effect)
            setDuration(next, effect.duration)
            for (const name of ["Acceleration", "Decelerate"]) next.node[name] = double(effect.node[name])
            next.node.AutoReverse = effect.node.AutoReverse
            next.node.RepeatCount = effect.node.RepeatCount
            next.node.End = effect.node.End
            sequence.effects[sequence.effects.indexOf(effect)] = next
            return next
        })
        for (const effect of picked) for (const name in values) setValue(tree, effect, name, values[name])
        // Each text once, however many of its paragraphs are picked.
        if (values.group) for (const effect of [...picked]) {
            if (!allOf(tree).includes(effect)) continue
            const made = regroup(tree, effect, values.group)
            picked = [...picked.filter(one => allOf(tree).includes(one)), ...made]
        }
        return picked
    })
}
function setValue(tree, effect, name, value) {
    const node = effect.node
    switch (name) {
    case "trigger": return setRole(effect, Role[value])
    case "delay": return setBegin(effect, value)
    case "duration": return setDuration(effect, value)
    case "repeat":
        node.RepeatCount = value === 1 ? null : typeof value === "number" ? double(value) : typed("com.sun.star.animations.Timing", 0)
        node.End = value === "click" ? event(Trigger.ON_NEXT) : null
        return
    case "rewind": node.Fill = short(value ? REMOVE : HOLD); return
    case "smoothStart": node.Acceleration = double(value ? 0.5 : 0); return
    case "smoothEnd": node.Decelerate = double(value ? 0.5 : 0); return
    case "reverse": node.AutoReverse = value; return
    case "option": {
        const known = effectLibrary()[effect.user["preset-id"]], option = known && optionOf(known.properties)
        if (option) writeOption(effect, option, value)
        return
    }
    case "sound": return setSound(effect, value)
    case "after": effect.after = value.does ? value : null; return
    case "iterate": return setIterate(effect, value)
    case "interval": if (effect.iterate) setInterval(effect, value * effect.duration); return
    case "path": for (const child of effect.children) if (child.Type === Node.MOTION) child.Path = value; return
    case "object": {
        const trigger = value >= 0 ? tree.page[value] : null
        const from = tree.sequences.find(sequence => sequence.effects.includes(effect))
        let to = trigger ? tree.sequences.find(sequence => sequence.trigger && same(sequence.trigger, trigger)) : tree.sequences[0]
        if (!to) tree.sequences.push(to = { trigger: trigger, effects: [] })
        if (to === from) return
        from.effects.splice(from.effects.indexOf(effect), 1)
        to.effects.push(effect)
        return
    }
    }
}
