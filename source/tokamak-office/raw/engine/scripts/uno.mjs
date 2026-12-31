// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// LibreOffice's objects as JavaScript's: obj.Property, obj.method(…), obj[0], obj["Name"], for (const x of obj).
// Enumeration values are their names ("CENTER"), structs plain objects.

const handler = {
    get(target, name) {
        if (name === "__id") return target.id
        if (name === Symbol.iterator) return () => bridge.list(target.id)[Symbol.iterator]()
        if (typeof name === "symbol" || name === "toJSON") return undefined
        if (bridge.isMethod(target.id, name)) return (...given) => bridge.invoke(target.id, name, given)
        return bridge.get(target.id, name)
    },
    set(target, name, value) {
        bridge.set(target.id, name, value)
        return true
    },
    has(target, name) { return typeof name === "string" && bridge.has(target.id, name) },
}

export function wrap(id) { return new Proxy({ id: id }, handler) }

export function service(name, ...given) {
    const context = bridge.context()
    return given.length ? context.ServiceManager.createInstanceWithArgumentsAndContext(name, given, context)
        : context.ServiceManager.createInstanceWithContext(name, context)
}
export function struct(type, members) { return bridge.make(type.startsWith("com.") ? type : "com.sun.star." + type, members ?? {}) }
export function typed(type, value) { return bridge.typed(type, value) }
export function supports(object, name) { return !!object && bridge.supports(object.__id, name.startsWith("com.") ? name : "com.sun.star." + name) }
export function same(one, other) { return !!one && !!other && bridge.same(one.__id, other.__id) }

// The document this process has: an engine holds one. While a chart in it is edited, that is one too.
export function document() {
    const desktop = service("com.sun.star.frame.Desktop")
    for (const component of desktop.Components) if (component && "CurrentController" in component && !read(component, "Parent", null)) return component
    return desktop.CurrentComponent
}
let edited = null
// Said before a presentation gets another view, which its slides are painted in: that is LibreOffice's current one at times.
export function keepView() { edited = hold(document().CurrentController) }
// The other view then paints the masters, or the slides again.
export function paintMasters({ on }) { for (const one of document().Controllers) if (!same(one, edited)) one.IsMasterPageMode = on }
export function controller() { return edited ?? document().CurrentController }

// What `change` does is one step of Undo, called `title`.
export function undoable(title, change) {
    const undo = document().UndoManager
    undo.enterUndoContext(title)
    try {
        return change()
    } finally {
        undo.leaveUndoContext()
    }
}

// A step of Undo for a change LibreOffice keeps none of. Both find their objects anew: those of a script end with it.
export function leaveStep(title, undo, redo) { document().UndoManager.addUndoAction(bridge.step(title, undo, redo)) }
// Sets properties whose changes LibreOffice does not put in Undo by itself (a slide's, a page style's…), as a step of it.
export function change(object, values, title) {
    const before = {}
    for (const name in values) before[name] = object[name]
    for (const name in values) object[name] = values[name]
    step(title ?? "", Object.keys(values).map(name => [object, name, [before[name]]]), Object.keys(values).map(name => [object, name, [object[name]]]))
}
// Puts a step in Undo that does the calls of `undo`, and those of `redo` the other way: [[object, "Property" or "method", [values]]…].
// "AnimationNode" of a slide takes the nodes its animation is made of, "CustomPresentations" of a document [name, slide, slide…] of each.
export function step(title, undo, redo) { bridge.undoStep(document().UndoManager.__id, title, undo, redo) }
// In a text Undo lets go of the object selected: with these at the end of a step it is selected again.
export function reselect() {
    const now = controller().Selection
    return now && supports(document(), "text.TextDocument") && !supports(now, "text.TextRanges") ? [[controller(), "select", [now]]] : []
}
// Keeps an object for the calls after this one.
export function hold(object) {
    bridge.hold(object.__id)
    return object
}
export function release(object) { bridge.release(object.__id) }
// What LibreOffice calls an object by in PresentationInfo and RenderSlide.
export function hash(object) { return bridge.hash(object.__id) }
// And what RenderSlide calls a shape before the number of one of its paragraphs.
export function shapeHash(shape) { return bridge.shapeHash(shape.__id) }

// A property that this object may not have, or that says nothing for a mixed selection.
export function read(object, name, otherwise) {
    try {
        const value = object[name]
        return value === undefined || value === null ? otherwise : value
    } catch (e) {
        return otherwise
    }
}

// What an animation is made of. LibreOffice's "Random" is another effect each time it is asked, now and then
// one that has not been told its object.
export function partsOf(node) {
    let parts = [...node]
    if ("initialize" in node) for (let tries = 0; tries < 30 && !parts.some(part => typeof read(part, "Target", 0) === "object"); ++tries) parts = [...node]
    return parts
}

// How many words (1) or letters (2) LibreOffice counts in a text, for the effects that go through them.
export function countParts(text, by) { return by === 1 ? (text.match(/[\p{L}\p{N}]+|\s+|[^\p{L}\p{N}\s]/gu) ?? []).length : text.length }

// A command of LibreOffice's, done when this returns.
export function dispatch(command, values) {
    const helper = service("com.sun.star.frame.DispatchHelper")
    return helper.executeDispatch(controller().Frame, command.startsWith(".uno:") ? command : ".uno:" + command, "", 0, values ? asList(values) : [])
}
export function asList(values) { return Object.keys(values).map(name => ({ __type: "com.sun.star.beans.PropertyValue", Name: name, Value: values[name] })) }
