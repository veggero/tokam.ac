// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// Shapes, pictures and text boxes, in any kind of document: drawing them, and how the ones selected look.
import { asList, controller, dispatch, document, hold, read, release, reselect, same, service, step, struct, undoable } from "uno.mjs"

const isText = () => "Text" in document()
export const isSlides = () => "CurrentPage" in controller()
export function page() { return isSlides() ? controller().CurrentPage : isText() ? document().DrawPage : controller().ActiveSheet.DrawPage }

// ---- drawing. Places come in twips of the document, as the view has them.

export const toLength = twips => Math.round(twips * 127 / 72)
const point = (x, y) => struct("awt.Point", { X: Math.round(x), Y: Math.round(y) })
export const size = (width, height) => struct("awt.Size", { Width: Math.round(width), Height: Math.round(height) })
const middleOf = points => ({ X: (points[0].X + points[1].X) / 2, Y: (points[0].Y + points[1].Y) / 2 })

// How far what LibreOffice made with its middle at `made` is to move to have it at `wanted`. On a slide places are the slide's;
// a text counts them from what the shape is held to, a sheet in the pixels of its cells: there the view had LibreOffice make it
// around the place wanted (DocumentView.centreNextOn), and all else follows from where that turned out to be.
function shift(made, wanted) { return isSlides() ? { X: 0, Y: 0 } : { X: made.X - wanted.X, Y: made.Y - wanted.Y } }

function letGo() { controller().select(isText() && "ShapeType" in (selected() ?? {}) ? selected().Anchor : null) }

function selected() { return controller().Selection?.[0] }

// Makes what `command` makes, over `from` to `to` (corners of a box, or ends of a line). `kind` is ShapeIndex's.
// `loose`: nobody chose the place, so a connector holds to nothing that happens to be there.
export function draw({ command, kind, title, from, to, points, loose }) {
    const ends = [point(toLength(from.x), toLength(from.y)), point(toLength(to.x), toLength(to.y))]
    const middle = middleOf(ends)
    const pair = kind === "connector" ? twoShapes() : null
    return undoable(title, () => {
        if (kind === "connector" && isText()) return connectorInText(command, ends, middle, loose)
        dispatch(kind === "arc" ? "Ellipse" : command)
        putAway()
        const shape = selected()
        if (!shape) return false
        if (kind === "line") {
            const line = shape.PolyPolygon[0], by = shift(middleOf(line), middle)
            shape.PolyPolygon = [ends.map(p => point(p.X + by.X, p.Y + by.Y))]
        } else if (kind === "measure" || kind === "connector") {
            const by = shift(middleOf([shape.StartPosition, shape.EndPosition]), middle)
            shape.StartPosition = point(ends[0].X + by.X, ends[0].Y + by.Y)
            shape.EndPosition = point(ends[1].X + by.X, ends[1].Y + by.Y)
            if (kind === "connector") {
                join(shape, pair, loose ? [] : ends)
                // Its handles are where it was made until it is selected anew.
                controller().select(null)
                controller().select(shape)
            }
        } else if (kind === "curve" || kind === "polygon" || kind === "freehand") {
            shape.PolyPolygonBezier = struct("drawing.PolyPolygonBezierCoords", {
                Coordinates: [points.map(p => point(toLength(p.x), toLength(p.y)))], Flags: [points.map(p => p.control ? "CONTROL" : "NORMAL")],
            })
        } else {
            const at = shape.Position, now = shape.Size
            const by = shift({ X: at.X + now.Width / 2, Y: at.Y + now.Height / 2 }, middle)
            const width = Math.abs(ends[1].X - ends[0].X), height = Math.abs(ends[1].Y - ends[0].Y)
            shape.Size = size(width, height)
            shape.Position = point(middle.X - width / 2 + by.X, middle.Y - height / 2 + by.Y)
            if (kind === "arc") {
                shape.CircleKind = command === "Arc" ? "ARC" : "CUT"
                shape.CircleStartAngle = command === "Arc" ? 0 : 22500
                shape.CircleEndAngle = command === "Arc" ? 18000 : 4500
            }
        }
        return true
    })
}

// Has the tool of `command` at hand, for what is drawn as the pointer would (DocumentView.draw).
export function take({ command }) {
    // The handles of what is selected would take the first press.
    letGo()
    dispatch(command)
}
// A sheet keeps its tool, and asked for the same again would only put it away. Asked twice for the pointer it has none,
// and is not left selecting objects alone.
export function putAway() {
    if (isText()) return
    if (isSlides()) return dispatch("SelectObject")
    dispatch("SelectObject")
    dispatch("SelectObject")
}

// LibreOffice's command for a connector in a text takes it away again as it makes it.
function connectorInText(command, ends, middle, loose) {
    dispatch("Line")
    const line = selected()
    if (!line) return false
    const at = line.Position, now = line.Size
    const by = shift({ X: at.X + now.Width / 2, Y: at.Y + now.Height / 2 }, middle)
    const shape = document().createInstance("com.sun.star.drawing.ConnectorShape")
    shape.AnchorType = line.AnchorType
    line.Anchor.Text.insertTextContent(line.Anchor, shape, false)
    const [, kind, start, end] = command.match(/^Connector(Lines|Line|Curve|)(?:(Arrow|Circle)(Start|End|s)|)$/)
    shape.EdgeKind = { "": "STANDARD", Lines: "LINES", Line: "LINE", Curve: "CURVE" }[kind]
    for (const name of ["Start", "End"]) {
        if (!start || (end !== "s" && end !== name)) continue
        shape["Line" + name + "Name"] = start
        shape["Line" + name + "Width"] = 300
        shape["Line" + name + "Center"] = start === "Circle"
    }
    // The first time moves what it is counted from.
    for (let i = 0; i < 2; ++i) {
        shape.StartPosition = point(ends[0].X + by.X, ends[0].Y + by.Y)
        shape.EndPosition = point(ends[1].X + by.X, ends[1].Y + by.Y)
    }
    page().remove(line)
    join(shape, null, loose ? [] : ends)
    controller().select(shape)
    return true
}

// The two shapes selected, which a new connector joins.
function twoShapes() {
    const chosen = controller().Selection
    return read(chosen, "Count", 0) === 2 ? [chosen[0], chosen[1]] : null
}

// Holds the ends of a connector to the shapes they are on, at the nearest side when they are near one.
function join(connector, pair, ends) {
    const names = ["Start", "End"]
    names.forEach((name, i) => {
        const shape = pair ? pair[i] : ends[i] && shapeAt(ends[i], connector)
        if (!shape) return
        connector[name + "Shape"] = shape
        if (pair) return
        const at = place(shape), now = shape.Size
        const x = (ends[i].X - at.X) / Math.max(1, now.Width), y = (ends[i].Y - at.Y) / Math.max(1, now.Height)
        const apart = [y, 1 - x, 1 - y, x], nearest = apart.indexOf(Math.min(...apart))
        // Sides are counted from the top, the clock's way. In the middle LibreOffice picks one as the shapes move.
        connector[name + "GluePointIndex"] = apart[nearest] < 0.25 ? nearest : -1
    })
}
// Where a shape is in the document. In a text its own place is counted from what it is held to.
function place(shape) {
    const at = shape.Position, from = isText() ? read(shape, "AnchorPosition", { X: 0, Y: 0 }) : { X: 0, Y: 0 }
    return { X: at.X + from.X, Y: at.Y + from.Y }
}
// What a connector can hold to: not another line, nor a box that only waits for its text.
function holds(shape) { return !/(Connector|Line|Measure)Shape$/.test(shape.ShapeType) && !read(shape, "IsEmptyPresentationObject", false) }
function shapeAt(at, except) {
    const all = Array.from(page())
    return all.reverse().find(shape => {
        if (same(shape, except) || !holds(shape)) return false
        const from = place(shape), now = shape.Size, near = 200
        return at.X >= from.X - near && at.Y >= from.Y - near && at.X <= from.X + now.Width + near && at.Y <= from.Y + now.Height + near
    })
}

// Where the shapes a connector can hold to are, or `all` of them: [{ x, y, width, height }] in twips.
export function places({ all }) {
    const twips = length => length * 72 / 127
    return Array.from(page()).filter(s => all || holds(s)).map(s => {
        const at = place(s), now = s.Size
        return { x: twips(at.X), y: twips(at.Y), width: twips(now.Width), height: twips(now.Height) }
    })
}

// ---- how the ones selected look

// The shapes selected; one whose text is being written counts too.
export function chosen() {
    const selection = controller().Selection
    if (!selection) return []
    if ("ShapeType" in selection) return [selection]
    if ("Count" in selection) return Array.from(selection).filter(s => s && "ShapeType" in s)
    const text = read(selection, "Text")
    return text && "ShapeType" in text ? [text] : []
}
// A picture, an object or a box of a text is no drawing there: some things have other names, and tenths for hundredths of a degree.
const framed = shape => isText() && "FrameStyleName" in shape
const ofFrames = { MoveProtect: ["PositionProtected", 1], SizeProtect: ["SizeProtected", 1], RotateAngle: ["GraphicRotation", 10] }
// The look of a group is that of what is in it.
export function leaves(shapes) { return shapes.reduce((all, s) => all.concat(kindOf(s) === "group" ? leaves(Array.from(s)) : [s]), []) }

const chart = "12DCAE26-281F-416F-A234-C3086127382E"
const kinds = { GroupShape: "group", ConnectorShape: "connector", GraphicObjectShape: "picture", TableShape: "table", MediaShape: "media", ChartShape: "chart", Shape3DSceneObject: "solid", ControlShape: "control",
    LineShape: "line", PolyLineShape: "line", OpenBezierShape: "line", OpenFreeHandShape: "line", MeasureShape: "measure",
    TextShape: "text", TitleTextShape: "text", OutlinerShape: "text", SubtitleShape: "text", NotesShape: "text", HeaderShape: "text", FooterShape: "text", DateTimeShape: "text", SlideNumberShape: "text" }
export function kindOf(shape) {
    const type = shape.ShapeType.split(".").pop(), frame = framed(shape)
    if (frame && "GraphicCrop" in shape) return "picture"
    if (frame && !("CLSID" in shape)) return "frame"
    if (frame || type === "OLE2Shape") return String(read(shape, "CLSID", "")).toUpperCase() === chart ? "chart" : "object"
    return kinds[type] ?? "shape"
}

const ofWhole = ["Size", "RotateAngle", "MoveProtect", "SizeProtect", "Name", "Title", "Description", "Decorative",
    "AnchorType", "TextWrap", "LeftMargin", "RightMargin", "TopMargin", "BottomMargin"]
const ofLook = ["FillStyle", "FillColor", "FillTransparence", "FillGradient", "FillGradientName", "FillHatch", "FillBackground", "FillBitmapName", "FillBitmapMode", "FillBitmapSizeX", "FillBitmapSizeY",
    "FillBitmapPositionOffsetX", "FillBitmapPositionOffsetY", "FillBitmapRectanglePoint",
    "LineStyle", "LineColor", "LineWidth", "LineTransparence", "LineDash", "LineDashName", "LineJoint", "LineCap", "LineStartName", "LineEndName", "LineStartWidth", "LineEndWidth", "LineStartCenter", "LineEndCenter", "EdgeKind",
    "TextAutoGrowHeight", "TextAutoGrowWidth", "TextFitToSize", "TextWordWrap", "TextLeftDistance", "TextRightDistance", "TextUpperDistance", "TextLowerDistance", "TextVerticalAdjust", "TextWritingMode",
    "Shadow", "ShadowColor", "ShadowTransparence", "ShadowXDistance", "ShadowYDistance", "ShadowBlur", "GlowEffectRadius", "GlowEffectColor", "GlowEffectTransparency", "SoftEdgeRadius",
    "AdjustLuminance", "AdjustContrast", "Gamma", "AdjustRed", "AdjustGreen", "AdjustBlue", "Transparency", "GraphicColorMode", "GraphicCrop",
    "UseFirstRowStyle", "UseLastRowStyle", "UseFirstColumnStyle", "UseLastColumnStyle", "UseBandingRowStyle", "UseBandingColumnStyle",
    "Loop", "Mute", "VolumeDB", "Zoom"]

// What LibreOffice has under other properties: reading it, undefined where there is none, and setting it.
const derived = {
    // The corner of its box as it is before it is turned: what LibreOffice has turns with it.
    Place: {
        read(shape) {
            if (framed(shape)) return shape.AnchorType === "AS_CHARACTER" ? undefined : { X: shape.HoriOrientPosition, Y: shape.VertOrientPosition }
            const at = shape.Position, now = shape.Size, angle = read(shape, "RotateAngle", 0) * Math.PI / 18000
            const x = now.Width / 2, y = now.Height / 2, sin = Math.sin(angle), cos = Math.cos(angle)
            return { X: Math.round(at.X + x * cos + y * sin - x), Y: Math.round(at.Y - x * sin + y * cos - y) }
        },
        set(shape, wanted) {
            if (framed(shape)) {
                for (const [axis, name] of [["X", "HoriOrient"], ["Y", "VertOrient"]]) {
                    if (wanted[axis] === undefined) continue
                    // At the left, in the middle… until it has a place of its own.
                    put(shape, name, 0)
                    put(shape, name + "Position", wanted[axis])
                }
                return
            }
            const at = shape.Position, now = derived.Place.read(shape)
            put(shape, "Position", point(at.X + (wanted.X ?? now.X) - now.X, at.Y + (wanted.Y ?? now.Y) - now.Y))
        },
    },
    CornerRadius: {
        read(shape) {
            const geometry = rounded(shape)
            if (!geometry) return "CustomShapeGeometry" in shape ? undefined : read(shape, "CornerRadius")
            return Math.round(member(geometry, "AdjustmentValues")[0].Value / 21600 * Math.min(shape.Size.Width, shape.Size.Height))
        },
        set(shape, radius) {
            const geometry = rounded(shape)
            if (!geometry) return put(shape, "CornerRadius", radius)
            const value = Math.max(0, Math.min(10800, Math.round(radius * 21600 / Math.max(1, Math.min(shape.Size.Width, shape.Size.Height)))))
            const values = member(geometry, "AdjustmentValues")
            values[0] = Object.assign({}, values[0], { Value: value })
            put(shape, "CustomShapeGeometry", geometry)
        },
    },
    Columns: {
        read(shape) {
            if (!("TextColumns" in shape)) return undefined
            const columns = read(shape, "TextColumns")
            return { count: Math.max(1, columns?.ColumnCount ?? 1), gap: columns ? read(columns, "AutomaticDistance", 0) : 0 }
        },
        set(shape, { count, gap }) {
            const columns = service("com.sun.star.text.TextColumns")
            columns.setColumnCount(count)
            columns.AutomaticDistance = gap
            put(shape, "TextColumns", columns)
        },
    },
}
function member(list, name) { return list.find(one => one.Name === name)?.Value }
// The geometry of a shape whose corners are as round as its first handle says.
function rounded(shape) {
    const geometry = read(shape, "CustomShapeGeometry")
    return geometry && /round-(rectangle|quadrat)$/.test(member(geometry, "Type") ?? "") && member(geometry, "AdjustmentValues")?.length ? geometry : null
}

function told(shape, name, frame) {
    // What these have are its border's.
    if (frame && /^(Line|TextVert)/.test(name)) return undefined
    const [own, per] = frame && ofFrames[name] || [name, 1], value = read(shape, own)
    return per === 1 || value === undefined ? value : value * per
}

// { kind, count, …properties }: null where they differ, left out where none has it.
export const math = "078B7ABA-54FC-457F-8551-6147E776A997"
export function isFormula(shape) { return String(read(shape, "CLSID", "")).toUpperCase() === math }
export function kind() {
    const first = chosen()[0]
    return !first ? "" : isFormula(first) ? "formula" : kindOf(first)
}
export function grouped() { return chosen().some(shape => kindOf(shape) === "group") }
export function look() {
    const whole = chosen()
    if (!whole.length) return null
    const parts = leaves(whole)
    const kindsOf = whole.map(kindOf)
    const out = { count: whole.length, kind: kindsOf.every(k => k === kindsOf[0]) ? kindsOf[0] : "mixed", parts: Array.from(new Set(parts.map(kindOf))) }
    const add = (name, values) => {
        const known = values.filter(v => v !== undefined)
        if (known.length) out[name] = known.every(v => JSON.stringify(v) === JSON.stringify(known[0])) ? known[0] : null
    }
    const frames = whole.map(framed), partFrames = parts.map(framed)
    ofWhole.forEach(name => add(name, whole.map((s, i) => told(s, name, frames[i]))))
    add("Place", whole.map(derived.Place.read))
    ofLook.forEach(name => add(name, parts.map((s, i) => told(s, name, partFrames[i]))))
    for (const name in derived) if (name !== "Place") add(name, parts.map(derived[name].read))
    return out
}

// What is changing, with what it was: one step of Undo however many times it changes until settle().
let held = null
// Set by the name of something, which may have none.
const named = { FillGradientName: "FillGradient", FillHatchName: "FillHatch", FillBitmapName: "FillBitmap", LineDashName: "LineDash" }
function call(shape, name) {
    const value = read(shape, name, null)
    if (!value && named[name]) return call(shape, named[name])
    return value === null ? [shape, "setPropertyToDefault", [name]] : [shape, name, [value]]
}
function put(shape, name, value) {
    if (!held.was.some(w => w.name === name && same(w.shape, shape))) {
        held.was.push({ shape: hold(shape), name: name, before: call(shape, name) })
    }
    // In a text LibreOffice would make a step of its own of it.
    const undo = document().UndoManager
    undo.lock()
    try {
        shape[name] = value
    } finally {
        undo.unlock()
    }
}
// Sets properties of all selected, as `look` names them. `live`: more of the same will come, until settle().
export function set({ values, title, live }) {
    held = held ?? { was: [] }
    held.title = title
    const whole = chosen(), parts = leaves(whole)
    for (const name in values) {
        for (const shape of ofWhole.includes(name) || name === "Place" ? whole : parts) {
            const frame = framed(shape), [own, per] = frame && ofFrames[name] || [name, 1]
            if (derived[name]) {
                if (derived[name].read(shape) !== undefined) derived[name].set(shape, values[name])
            } else if (own in shape) {
                const value = values[name], struct = value && typeof value === "object" && !Array.isArray(value) && !value.__id
                // The corner that stays is put back with it.
                if (name === "Size" && !frame) put(shape, "Position", shape.Position)
                // A struct may be given in part.
                put(shape, own, struct ? Object.assign({}, shape[own], value) : per === 1 ? value : Math.round(value / per))
            }
        }
    }
    if (!live) settle()
    // Held to something else in a text, one is let go of.
    if (whole.length === 1 && !chosen().length) controller().select(whole[0])
}
export function settle() {
    if (!held) return
    const { title, was } = held
    held = null
    if (!was.length) return
    // The size and the angle move things, so the place comes after.
    const order = was.filter(w => w.name !== "Position").concat(was.filter(w => w.name === "Position"))
    const again = reselect()
    step(title, [...order.map(w => w.before), ...again], [...order.map(w => call(w.shape, w.name)), ...again])
    was.forEach(w => release(w.shape))
}
// Fills what is selected with a picture of a file.
export function fillWith({ url, title }) {
    const graphic = service("com.sun.star.graphic.GraphicProvider").queryGraphic(asList({ URL: url }))
    if (!graphic) return false
    set({ values: { FillBitmap: graphic, FillStyle: "BITMAP" }, title: title })
    return true
}
// The pictures selected as they were made, as wide as they are now.
export function resetPicture({ title }) {
    set({ live: true, title: title, values: { AdjustLuminance: 0, AdjustContrast: 0, AdjustRed: 0, AdjustGreen: 0, AdjustBlue: 0, Transparency: 0, GraphicColorMode: "STANDARD",
        GraphicCrop: { Left: 0, Right: 0, Top: 0, Bottom: 0 } } })
    for (const shape of leaves(chosen())) {
        const made = kindOf(shape) === "picture" && read(shape.Graphic, "SizePixel", null)
        if (!made || !made.Width) continue
        if (!framed(shape)) put(shape, "Position", shape.Position)
        put(shape, "Size", size(shape.Size.Width, shape.Size.Width * made.Height / made.Width))
    }
    settle()
}
// Turns every one selected around its middle, by degrees against the clock.
export function turn({ by, title }) {
    held = held ?? { was: [] }
    held.title = title
    for (const shape of chosen()) {
        // A picture of a text has its own, in tenths.
        const [name, one] = read(shape, "RotateAngle", null) !== null ? ["RotateAngle", 100] : ["GraphicRotation", 10]
        const before = read(shape, name, null)
        if (before === null) continue
        if (one === 100) put(shape, "Position", shape.Position)
        put(shape, name, (Math.round(before + by * one) + 720 * one) % (360 * one))
    }
    settle()
}

// The language of the text of the first one selected, or of the first there is; "zxx" for none.
const nameOf = locale => locale.Country ? locale.Language + "-" + locale.Country : locale.Language
function cells(table) {
    const all = [], { RowCount: rows, ColumnCount: columns } = table.Model
    for (let row = 0; row < rows; ++row) for (let column = 0; column < columns; ++column) all.push(table.Model.getCellByPosition(column, row))
    return all
}
const together = lists => [].concat(...lists)
const texts = () => together(leaves(chosen().length ? chosen() : isSlides() ? together(Array.from(document().DrawPages).map(page => Array.from(page))) : Array.from(page()))
    .map(shape => (kindOf(shape) === "table" ? cells(shape) : [shape]))).filter(text => "CharLocale" in text)
export function language() {
    const locale = texts().map(shape => read(shape, "CharLocale", null)).find(one => one)
    return locale ? nameOf(locale) : null
}
export function setLanguage({ language, title }) {
    const [name, country] = language.split("-")
    held = held ?? { was: [] }
    held.title = title
    texts().forEach(shape => put(shape, "CharLocale", struct("lang.Locale", { Language: name, Country: country ?? "", Variant: "" })))
    settle()
}

// ---- tables on a slide

// The styles there are, with the colors of their cells: { name, head, odd, body }, each "#rrggbb" or "".
export function tableStyles() {
    const styles = document().StyleFamilies.getByName("table")
    const color = cell => (cell && cell.FillStyle === "SOLID" ? "#" + cell.FillColor.toString(16).padStart(6, "0") : "")
    return styles.getElementNames().map(name => {
        const style = styles.getByName(name)
        return { name: name, head: color(style.getByName("first-row")), odd: color(style.getByName("odd-rows")), body: color(style.getByName("body")) }
    })
}
export function tableStyle() {
    const table = chosen().find(shape => kindOf(shape) === "table")
    return { name: table ? read(table, "TableTemplate", null)?.Name ?? "" : "" }
}
export function setTableStyle({ name, title }) {
    const style = document().StyleFamilies.getByName("table").getByName(name)
    const tables = chosen().filter(shape => kindOf(shape) === "table")
    const was = tables.map(table => [table, "TableTemplate", [table.TableTemplate]])
    tables.forEach(table => { table.TableTemplate = style })
    step(title, was, tables.map(table => [table, "TableTemplate", [style]]))
}

// ---- what is put on a slide

// What the window's command puts on the slide, in its middle: LibreOffice has it in that of what it takes for the view.
export function toMiddle(shape, at) {
    const on = page(), now = shape.Size
    const middle = at ? { x: toLength(at.x), y: toLength(at.y) } : { x: on.Width / 2, y: on.Height / 2 }
    shape.Position = point(middle.x - now.Width / 2, middle.y - now.Height / 2)
}
// In the middle of the slide, or around `at` in twips; one larger than the slide is made to fit it.
export function insert({ command, given, at, title }) {
    const before = page().Count
    undoable(title, () => {
        dispatch(command, given)
        const all = page()
        if (all.Count <= before) return
        const shape = all.getByIndex(all.Count - 1), now = shape.Size
        const fit = Math.min(1, all.Width * 0.8 / now.Width, all.Height * 0.8 / now.Height)
        if (fit < 1) shape.Size = size(now.Width * fit, now.Height * fit)
        toMiddle(shape, at)
        // LibreOffice starts to edit what is in it; selecting it again puts an end to that.
        select(shape)
    })
}
export function select(shape) {
    controller().select(null)
    controller().select(shape)
}
