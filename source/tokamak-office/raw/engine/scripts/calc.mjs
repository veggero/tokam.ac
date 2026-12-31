// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import { set } from "settings.mjs"
import { document, controller, dispatch, leaveStep, read, service, struct, supports, typed, undoable } from "uno.mjs"

export function sheet() { return controller().ActiveSheet }
// The ranges selected; none while an object is.
export function ranges() {
    const selected = document().CurrentSelection
    if (supports(selected, "sheet.SheetCellRanges")) return [...selected]
    return supports(selected, "sheet.SheetCellRange") ? [selected] : []
}

// Names and places.

const letters = column => { let name = ""; for (let n = column + 1; n > 0; n = Math.floor((n - 1) / 26)) name = String.fromCharCode(65 + (n - 1) % 26) + name; return name }
export function nameOf(a) {
    const from = letters(a.StartColumn) + (a.StartRow + 1)
    return a.StartColumn === a.EndColumn && a.StartRow === a.EndRow ? from : from + ":" + letters(a.EndColumn) + (a.EndRow + 1)
}

// Every name of the workbook and of this sheet: [{ name, content }].
export function names() {
    const out = []
    for (const named of [document().NamedRanges, sheet().NamedRanges])
        for (const one of named) out.push({ name: one.Name, content: one.Content.replace(/\$/g, "") })
    for (const one of document().DatabaseRanges) out.push({ name: one.Name, content: document().Sheets[one.DataArea.Sheet].Name + "." + nameOf(one.DataArea) })
    return out.sort((a, b) => a.name.localeCompare(b.name))
}

export function isRange(text) {
    try {
        return document().Sheets.getCellRangesByName(text).length > 0
    } catch (e) {
        return false
    }
}

// Goes to a cell, a range, a sheet or a name: "B12", "Sheet2.A1:C4", "12", "Total". A word that is none of them
// becomes the name of what is selected. Says which: "went", "named", or "" when it cannot be a name.
export function goTo({ text }) {
    if (isRange(text) || /^\d+$/.test(text) || document().Sheets.hasByName(text) || names().some(n => n.name.toLowerCase() === text.toLowerCase())) {
        dispatch("GoToCell", { ToPoint: text })
        return "went"
    }
    if (!/^[A-Za-z_\u00aa-\uffff][\w.\u00aa-\uffff]*$/.test(text) || !ranges().length) return ""
    const area = ranges()[0].RangeAddress
    const content = "$'" + sheet().Name.replace(/'/g, "''") + "'." + nameOf(area).replace(/([A-Z]+)(\d+)/g, "$$$1$$$2")
    document().NamedRanges.addNewByName(text, content, struct("table.CellAddress", { Sheet: area.Sheet, Column: 0, Row: 0 }), 0)
    return "named"
}

// Every function there is: [{ name, text, arguments: [{ name, text, optional }], endless }].
export function functions() {
    const out = []
    for (const one of service("com.sun.star.sheet.FunctionDescriptions")) {
        const f = {}
        for (const { Name, Value } of one) f[Name] = Value
        out.push({ name: f.Name, text: f.Description, category: f.Category, arguments: (f.Arguments ?? []).map(a => ({ name: a.Name.trim(), text: a.Description, optional: a.IsOptional })) })
    }
    return out.sort((a, b) => a.name < b.name ? -1 : 1)
}

// Columns and rows. `spans` is [first, last, first, last…]; lengths there are in 1/100 mm.

function lines(vertical, first, last) {
    return vertical ? sheet().getCellRangeByPosition(0, first, 0, last).Rows : sheet().getCellRangeByPosition(first, 0, last, 0).Columns
}
export function setSize({ vertical, spans, size, title }) {
    undoable(title, () => {
        for (let i = 0; i < spans.length; i += 2) {
            const them = lines(vertical, spans[i], spans[i + 1])
            if (size <= 0) them.IsVisible = false
            else {
                them.IsVisible = true
                them[vertical ? "Height" : "Width"] = size
            }
        }
    })
}
export function fitSize({ vertical, spans, title }) {
    undoable(title, () => {
        for (let i = 0; i < spans.length; i += 2) lines(vertical, spans[i], spans[i + 1])[vertical ? "OptimalHeight" : "OptimalWidth"] = true
    })
}
// Folds or opens a group, or with -1 for its number those of a level and further in; `before` is how the groups were.
export function fold({ columns, level, number, folded, before, title }) {
    const part = sheet().RangeAddress.Sheet
    const again = groups => {
        controller().ActiveSheet = document().Sheets.getByIndex(part)
        for (const group of groups) bridge.fold(columns, group.level, group.number, group.folded)
    }
    const wanted = [{ level, number, folded }]
    again(wanted)
    leaveStep(title, () => again(before), () => again(wanted))
}

// Sheets.

export function sheets() {
    // With several sheets selected, the cells are so in all of them.
    const cells = document().CurrentSelection
    const selected = supports(cells, "sheet.SheetCellRanges") && cells.Count < 500 ? cells.RangeAddresses.map(a => a.Sheet) : [sheet().RangeAddress.Sheet]
    return [...document().Sheets].map((s, i) => ({ name: s.Name, shown: s.IsVisible, scenario: s.IsScenario, color: colorOf(s.TabColor), locked: s.isProtected(), selected: selected.includes(i) }))
}
export function color(value) { return "#" + value.toString(16).padStart(6, "0") }
// "" for none, or the automatic one.
function colorOf(value) { return value < 0 ? "" : color(value) }
// A name not taken: "Sheet 4", "Budget 2".
function freeName(name, from) {
    const all = document().Sheets
    let n = from
    while (all.hasByName(name + " " + n)) ++n
    return name + " " + n
}

export function addSheet({ at, name, title }) {
    const all = document().Sheets
    undoable(title, () => all.insertNewByName(freeName(name, all.Count + 1), at))
    selectSheets({ sheets: [at] })
    return at
}
// Says whether that could be its name.
export function renameSheet({ at, name, title }) {
    try {
        undoable(title, () => { document().Sheets[at].Name = name })
    } catch (e) {}
    return document().Sheets[at].Name === name
}
// `sheets` are places; they go before what is at `to`, or after it when they come from its left.
export function moveSheets({ sheets, to, title }) {
    const all = document().Sheets
    const names = sheets.map(i => all[i].Name)
    undoable(title, () => names.forEach((name, i) => {
        const from = [...all.ElementNames].indexOf(name)
        all.moveByName(name, from < to ? to + 1 : to + i)
    }))
    // Shown and selected where they went, and not what is in their places.
    controller().setActiveSheet(all.getByName(names[0]))
    selectSheets({ sheets: names.map(name => [...all.ElementNames].indexOf(name)) })
}
export function copySheets({ sheets, title }) {
    const all = document().Sheets, last = Math.max(...sheets)
    undoable(title, () => sheets.map(i => all[i].Name).forEach((name, i) => all.copyByName(name, freeName(name.replace(/ \d+$/, ""), 2), last + 1 + i)))
    selectSheets({ sheets: [last + 1] })
    return last + 1
}
export function removeSheets({ sheets, title }) {
    const all = document().Sheets
    undoable(title, () => sheets.map(i => all[i].Name).forEach(name => all.removeByName(name)))
}
export function showSheets({ sheets, shown, title }) {
    undoable(title, () => { for (const i of sheets) document().Sheets[i].IsVisible = shown })
}
// "" for none.
export function colorSheets({ sheets, color, title }) {
    undoable(title, () => { for (const i of sheets) document().Sheets[i].TabColor = color === "" ? -1 : parseInt(color.slice(1), 16) })
}
export function selectSheets({ sheets }) { dispatch("SelectTables", { Tables: typed("[]long", sheets) }) }

// How the first number of some cells is written: what they hold themselves, and what their formulas give.
function firstFormat(cells) {
    const firsts = [cells.queryContentCells(3), cells.queryFormulaCells(1)].map(found => found.RangeAddresses[0]).filter(area => area)
    const first = firsts.sort((a, b) => a.StartRow - b.StartRow || a.StartColumn - b.StartColumn)[0]
    return (first ? sheet().getCellByPosition(first.StartColumn, first.StartRow) : cells.getCellByPosition(0, 0)).NumberFormat
}
// What the selected cells come to, written as the first number of them is: { SUM: { value, text }, … }.
export function status({ functions }) {
    const selected = document().CurrentSelection
    if (supports(selected, "sheet.SheetCell") || !supports(selected, "sheet.SheetCellRange") && !supports(selected, "sheet.SheetCellRanges")) return {}
    const formatter = service("com.sun.star.util.NumberFormatter")
    formatter.attachNumberFormatsSupplier(document())
    const format = firstFormat(ranges()[0]), numbers = compute(selected, "COUNTNUMS")
    const out = {}
    for (const name of functions) {
        const counts = name === "COUNT" || name === "COUNTNUMS"
        const value = counts || numbers ? compute(selected, name) : null
        if (value || value === 0 && !counts) out[name] = { value, text: counts ? String(value) : formatter.convertNumberToString(format, value) }
    }
    return out
}
// Null where there is nothing it can be computed of.
function compute(cells, name) {
    try {
        return cells.computeFunction(name)
    } catch (e) {
        return null
    }
}

// The look of the selected cells: { horizontal, vertical, …, format }, null where they differ; nothing when there are none.

const looks = { style: "CellStyle", horizontal: "HoriJustify", vertical: "VertJustify", indent: "ParaIndent", wrapped: "IsTextWrapped", shrunk: "ShrinkToFit", turned: "RotateAngle", stacked: "Orientation", fill: "CellBackColor", format: "NumberFormat" }

export function cells() {
    const all = document().CurrentSelection
    if (!ranges().length) return null
    const names = Object.values(looks), values = all.getPropertyValues(names), states = all.getPropertyStates(names)
    const out = { merged: ranges().some(range => range.IsMerged) }
    Object.keys(looks).forEach((look, i) => out[look] = states[i] === "AMBIGUOUS_VALUE" ? null : values[i])
    // What comes from styles is not told to differ.
    if (out.style === null) {
        const parts = all.UniqueCellFormatRanges
        const some = Array.from({ length: Math.min(parts.Count, 50) }, (_, i) => parts[i].getPropertyValues(names))
        Object.keys(looks).forEach((look, i) => { if (some.some(part => part[i] !== some[0][i])) out[look] = null })
    }
    if (out.format !== null) {
        const first = ranges()[0].getCellByPosition(0, 0)
        out.format = Object.assign(describe(out.format), { example: first.String })
    }
    return out
}
export function setCells({ values, title }) {
    const all = document().CurrentSelection
    undoable(title, () => { for (const name in values) all[name] = values[name] })
}

// Formats of numbers.

const kinds = { text: 256, percent: 128, currency: 8, scientific: 32, fraction: 64, datetime: 6, date: 2, time: 4, boolean: 1024, number: 16 }

function describe(key) {
    const all = document().NumberFormats, format = all.getByKey(key), locale = format.Locale
    const general = format.FormatString === all.getByKey(all.getStandardFormat(kinds.number, locale)).FormatString
    return { kind: general ? "general" : Object.keys(kinds).find(kind => (format.Type & kinds[kind]) === kinds[kind]) ?? "custom",
        code: format.FormatString, decimals: format.Decimals, thousands: format.ThousandsSeparator, red: format.NegativeRed, zeros: format.LeadingZeros }
}
function localeOf() { return document().NumberFormats.getByKey(ranges()[0].getCellByPosition(0, 0).NumberFormat).Locale }
function keyOf(code, locale) {
    const all = document().NumberFormats, known = all.queryKey(code, locale, false)
    return known >= 0 ? known : all.addNew(code, locale)
}
// A code with other { decimals, thousands, red }; what else is written in it stays.
function rewritten(code, { decimals, thousands, red }, locale) {
    const { decimalSeparator: point, thousandSeparator: comma } = service("com.sun.star.i18n.LocaleData").getLocaleItem(locale)
    const plain = text => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
    const digits = new RegExp("\"[^\"]*\"|\\\\.|\\[[^\\]]*\\]|([#0?][#0?" + plain(comma) + "]*)(" + plain(point) + "[#0?]+)?", "g")
    const sections = code.match(/(?:"[^"]*"|\\.|\[[^\]]*\]|[^;])+/g).map(section => {
        let found = false
        return section.replace(digits, (all, whole, part) => {
            if (!whole || found) return all
            found = true
            if (thousands !== undefined) whole = thousands ? "#" + comma + "##0" : "0"
            return whole + (decimals === undefined ? part ?? "" : decimals > 0 ? point + "0".repeat(decimals) : "")
        })
    })
    if (red === undefined) return sections.join(";")
    // The color by its name in this language.
    const word = document().NumberFormats.generateFormat(0, locale, false, true, 0, 1).match(/\[.*?\]/)[0]
    if (sections.length < 2) sections.push("-" + sections[0])
    sections[1] = (red ? word : "") + sections[1].replace(word, "")
    return (sections.length === 2 && sections[1] === "-" + sections[0] ? sections.slice(0, 1) : sections).join(";")
}
// Another kind, a code, or the code there with a `change`. Says whether that is a format.
export function setFormat({ kind, code, change, title }) {
    const all = document().NumberFormats, locale = localeOf()
    let key
    try {
        if (kind) key = kind === "general" ? all.getStandardFormat(kinds.number, locale) : kind === "number" ? all.getFormatIndex(4, locale) : all.getStandardFormat(kinds[kind], locale)
        else if (change) {
            const now = describe(ranges()[0].getCellByPosition(0, 0).NumberFormat)
            key = keyOf(rewritten(now.kind === "general" ? "0" : now.code, change, locale), locale)
        } else key = keyOf(code, locale)
    } catch (e) {
        return false
    }
    setCells({ values: { NumberFormat: key }, title })
    return true
}
// The ways a kind can be written, each as it writes the cell: [{ code, text }].
export function formats({ kind }) {
    const all = document().NumberFormats, locale = localeOf()
    const formatter = service("com.sun.star.util.NumberFormatter")
    formatter.attachNumberFormatsSupplier(document())
    const now = new Date()
    const value = ranges()[0].getCellByPosition(0, 0).Value || (kind === "date" || kind === "time" || kind === "datetime" ? 25569 + (now.getTime() - now.getTimezoneOffset() * 60000) / 86400000 : 1234.5)
    const codes = all.queryKeys(kinds[kind], locale, false).map(key => all.getByKey(key)).filter(f => !f.NegativeRed && (f.Type & ~1) === kinds[kind]).map(f => f.FormatString).filter(code => !/^\[(~|NatNum)/.test(code))
    if (kind === "currency") codes.push(...["€", "$", "£", "¥", "CHF"].map(sign => "[$" + sign + "] #,##0.00"))
    const out = []
    for (const code of codes) {
        const text = formatter.convertNumberToString(keyOf(code, locale), value)
        if (!out.some(one => one.text === text)) out.push({ code, text })
    }
    return out
}

// Cell styles, as each looks.
const usual = ["Default", "Heading 1", "Heading 2", "Result", "Good", "Neutral", "Bad", "Warning", "Error", "Note"]
export function styles({ all }) {
    const out = []
    for (const style of document().StyleFamilies.CellStyles) {
        const own = style.isUserDefined(), place = usual.indexOf(style.Name)
        if (read(style, "Hidden", false) || !all && !own && place < 0 && !style.isInUse()) continue
        const line = side => { const it = style[side]; return it.OuterLineWidth + it.InnerLineWidth > 0 ? color(it.Color) : "" }
        out.push({ name: style.Name, text: style.DisplayName, own, place: own ? 2.5 : place < 0 ? 100 : place, fill: colorOf(style.CellBackColor), color: colorOf(style.CharColor),
            bold: style.CharWeight > 110, italic: style.CharPosture !== "NONE", underlined: style.CharUnderline > 0, font: style.CharFontName, top: line("TopBorder"), bottom: line("BottomBorder") })
    }
    return out.sort((a, b) => a.place - b.place || a.text.localeCompare(b.text))
}

// What is on or off of the sheet, of how it is shown and of the workbook.

export function modes() {
    const view = controller(), here = sheet(), book = document()
    return {
        filter: !!filterAt(), formulas: view.ShowFormulas, grid: view.ShowGrid, headers: view.HasColumnRowHeaders, zeros: view.ShowZeroValues, kinds: view.IsValueHighlightingEnabled, notes: view.ShowNotes,
        objects: view.ShowObjects === 0, outline: view.IsOutlineSymbolsSet,
        backward: here.TableLayout === 1, protected: here.isProtected(), locked: book.isProtected(), automatic: book.isAutomaticCalculationEnabled(), recording: read(book, "RecordChanges", false),
        links: book.SheetLinks.Count + book.AreaLinks.Count + book.DDELinks.Count + book.ExternalDocLinks.Count > 0,
        completing: service("com.sun.star.sheet.GlobalSheetSettings").DoAutoComplete,
        locks: ranges().length ? document().CurrentSelection.CellProtection.IsLocked : null,
    }
}
// The filter the cursor is in, if any.
function filterAt() {
    const cells = ranges()[0]?.RangeAddress
    if (!cells) return null
    const around = range => {
        const area = range.DataArea
        return range.AutoFilter && area.Sheet === cells.Sheet && area.StartColumn <= cells.StartColumn && area.EndColumn >= cells.StartColumn && area.StartRow <= cells.StartRow && area.EndRow >= cells.StartRow
    }
    const unnamed = read(document(), "UnnamedDatabaseRanges")
    if (unnamed?.hasByTable(cells.Sheet) && around(unnamed.getByTable(cells.Sheet))) return unnamed.getByTable(cells.Sheet)
    return [...document().DatabaseRanges].find(around) ?? null
}
// Where charts, pictures and shapes are on the sheet: [position, size] of each.
export function shapes() {
    const page = sheet().DrawPage
    return Array.from({ length: page.Count }, (_, i) => page.getByIndex(i)).map(shape => [shape.Position, shape.Size])
}
// "SheetName", "DateTime" or "DocInfo.Title" after what is in the first selected cell.
export function insertField({ name, title }) {
    const at = ranges()[0]?.getCellByPosition(0, 0)
    if (at) undoable(title, () => {
        const field = document().createInstance("com.sun.star.text.TextField." + name), end = at.createTextCursor()
        if (name === "DateTime") field.IsDate = true
        end.gotoEnd(false)
        at.insertTextContent(end, field, false)
    })
}
// The chart being edited, a document in this one, or the one selected: what it shows.
export function chart() {
    const edited = [...service("com.sun.star.frame.Desktop").Components].find(one => one && read(one, "Parent", null) && supports(one, "chart.ChartDocument"))
    const all = document().CurrentSelection, shape = !edited && supports(all, "drawing.ShapeCollection") && all.Count === 1 ? all[0] : null
    const chart = edited ?? (shape && String(read(shape, "CLSID", "")).toUpperCase() === "12DCAE26-281F-416F-A234-C3086127382E" ? shape.Model : null)
    return chart ? { edited: !!edited, legend: chart.HasLegend, deep: read(chart.Diagram, "Dim3D", false) } : null
}
// Does so with the one selected, as a double click does.
export function editChart() { if (!chart()?.edited) dispatch("ObjectMenue", { VerbID: typed("short", 0) }) }
// The last of so many that begins before a place.
function lastBefore(place, count, startOf) {
    let low = 0, high = count - 1
    while (low < high) {
        const middle = low + high + 1 >> 1
        if (startOf(middle) < place) low = middle
        else high = middle - 1
    }
    return low
}
function columnAt(x) { return lastBefore(x, sheet().Columns.Count, at => sheet().getCellByPosition(at, 0).Position.X) }
function rowAt(y) { return lastBefore(y, sheet().Rows.Count, at => sheet().getCellByPosition(0, at).Position.Y) }
// Where the cells there is something in or over are, or the selected ones: [column, row, columns, rows].
export function extent({ selected }) {
    const areas = selected ? ranges().map(range => range.RangeAddress) : []
    if (!areas.length) {
        const cursor = sheet().createCursor(), ends = shapes().map(([at, size]) => [at.X + size.Width, at.Y + size.Height])
        cursor.gotoEndOfUsedArea(false)
        const used = cursor.RangeAddress, farthest = side => Math.max(0, ...ends.map(end => end[side]))
        areas.push({ StartColumn: 0, StartRow: 0, EndColumn: Math.max(used.EndColumn, columnAt(farthest(0))), EndRow: Math.max(used.EndRow, rowAt(farthest(1))) })
    }
    const least = name => Math.min(...areas.map(area => area[name])), most = name => Math.max(...areas.map(area => area[name]))
    return [least("StartColumn"), least("StartRow"), most("EndColumn") - least("StartColumn") + 1, most("EndRow") - least("StartRow") + 1]
}
export function setView({ values }) { for (const name in values) controller()[name] = values[name] }
export function calculateAlways({ on }) { document().enableAutomaticCalculation(on) }
// The sheet and its lines have these colors, and words with none of their own are light on a dark sheet.
let wasDark = false
export function setColors({ dark, sheet, lines }) {
    const settings = "/org.openoffice.Office.", scheme = "COLOR_SCHEME_LIBREOFFICE_" + (dark ? "DARK" : "LIGHT"), schemes = settings + "UI/ColorScheme"
    const colorOf = (name, value) => ({ path: schemes + "/ColorSchemes/" + scheme + "/" + name, name: "Color", value: parseInt(value.slice(1), 16), type: "int" })
    // None of this is a change of the workbook, though its drawing styles take it for one.
    const book = document(), changed = book.isModified()
    book.UndoManager.lock()
    set([{ path: settings + "Common/Appearance", name: "ApplicationAppearance", value: dark ? 2 : 1, type: "short" },
        { path: settings + "Common/Appearance", name: "UseOnlyWhiteDocBackground", value: "false", type: "boolean" },
        colorOf("DocColor", sheet), colorOf("CalcGrid", lines),
        // It is this one that has the cells drawn again.
        { path: schemes, name: "CurrentColorScheme", value: scheme, type: "string" }])
    // Charts keep the words they have drawn until they change.
    if (dark !== wasDark) for (const one of book.Sheets) for (const chart of one.Charts) {
        const drawn = chart.EmbeddedObject, before = drawn.isModified()
        drawn.setModified(true)
        drawn.setModified(before)
    }
    wasDark = dark
    book.UndoManager.unlock()
    book.setModified(changed)
}
