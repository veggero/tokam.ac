// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// Conditional formatting: a rule is { kind: "value" | "formula" | "date" | "scale" | "bar" | "icons", … } of some cells.

import { asList, document, controller, dispatch, leaveStep, service, typed, undoable } from "uno.mjs"
import { color, isRange, nameOf, names, ranges, sheet } from "calc.mjs"

const kinds = ["value", "scale", "bar", "icons", "date"]
const formula = 24
// Both ends of a bar are found by LibreOffice unless told.
const scaleStops = ["least", "most", "percentile", "value", "percent", "formula"], barStops = ["", "auto", "most", "percentile", "value", "percent", "formula"], iconStops = ["least", "percentile", "value", "percent", "formula"]
// Sets of icons as LibreOffice's commands number them, by how its objects do.
const icons = [0, 1, 2, 3, 4, 5, 6, 7, 8, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const stop = names => one => ({ type: names[one.Type], value: one.Formula })

function ruleOf(entry) {
    const kind = kinds[entry.Type]
    if (kind === "value") return { kind: entry.Operator === formula ? "formula" : "value", operator: entry.Operator, first: entry.Formula1, second: entry.Formula2, style: entry.StyleName }
    if (kind === "date") return { kind, date: entry.DateType, style: entry.StyleName }
    if (kind === "scale") return { kind, stops: entry.ColorScaleEntries.map(one => Object.assign(stop(scaleStops)(one), { color: color(one.Color & 0xffffff) })) }
    if (kind === "bar") return { kind, stops: entry.DataBarEntries.map(stop(barStops)), color: color(entry.Color & 0xffffff), negative: entry.UseNegativeColor ? color((entry.NegativeColor ?? 0xff0000) & 0xffffff) : "",
        gradient: entry.UseGradient, axis: entry.AxisPosition, shown: entry.ShowValue }
    const stops = entry.IconSetEntries.map(stop(iconStops))
    const set = entry.Icons === null ? (stops.length === 5 ? 21 : 9) : stops.length === 5 && entry.Icons === 11 ? 18 : icons[entry.Icons]
    return { kind, stops, set, reversed: entry.Reverse, shown: entry.ShowValue }
}
function fill(entry, rule) {
    const stops = (list, names) => list.forEach((one, i) => {
        if (rule.stops[i].type) one.Type = names.indexOf(rule.stops[i].type)
        if (rule.stops[i].value !== "") one.Formula = rule.stops[i].value
        if (rule.stops[i].color) one.Color = parseInt(rule.stops[i].color.slice(1), 16)
    })
    switch (rule.kind) {
    case "value":
    case "formula":
        entry.Operator = rule.kind === "formula" ? formula : rule.operator
        // Text is looked for as it is written.
        const as = rule.kind === "formula" ? text => text.replace(/^=/, "") : rule.operator >= 20 ? text => /^".*"$/.test(text) ? text : "\"" + text.replace(/"/g, "\"\"") + "\"" : written
        if (rule.first) entry.Formula1 = as(rule.first)
        if (rule.second) entry.Formula2 = as(rule.second)
        entry.StyleName = rule.style
        break
    case "date":
        entry.DateType = rule.date
        entry.StyleName = rule.style
        break
    case "scale": stops(entry.ColorScaleEntries, scaleStops); break
    case "bar":
        stops(entry.DataBarEntries, barStops)
        entry.Color = parseInt(rule.color.slice(1), 16)
        entry.UseNegativeColor = rule.negative !== ""
        if (rule.negative) entry.NegativeColor = parseInt(rule.negative.slice(1), 16)
        entry.UseGradient = rule.gradient
        entry.AxisPosition = rule.axis
        entry.ShowValue = rule.shown
        break
    case "icons":
        stops(entry.IconSetEntries, iconStops)
        entry.Reverse = rule.reversed
        entry.ShowValue = rule.shown
    }
}

function formats() { return sheet().ConditionalFormats.getConditionalFormats() }
function formatOf(id) { return formats().find(format => format.ID === id) }

// The names of the selected cells.
export function selection() { return ranges().map(range => nameOf(range.RangeAddress)).join("; ") }

// Every rule of the sheet; `here` are those of the selected cells.
export function rules() {
    const selected = ranges().map(range => range.RangeAddress), out = []
    const meet = a => selected.some(b => a.StartColumn <= b.EndColumn && b.StartColumn <= a.EndColumn && a.StartRow <= b.EndRow && b.StartRow <= a.EndRow)
    for (const format of formats()) {
        const places = format.Range.RangeAddresses
        for (let i = 0; i < format.Count; ++i)
            out.push(Object.assign(ruleOf(format[i]), { format: format.ID, entry: i, cells: places.map(nameOf).join("; "), here: places.some(meet) }))
    }
    return out
}

// LibreOffice's objects of these rules change without a step of Undo, a repaint or the cells knowing.
// A rule put on an empty cell aside is a step, which keeps all those of the sheet as they were; another one,
// after the change, keeps them as they are; and gone through once, back and forth, they are painted.
function change(title, aside, what) {
    const { Sheet: at, StartColumn: column, StartRow: row } = aside.RangeAddress
    const cell = () => document().Sheets[at].getCellByPosition(column, row)
    const stamp = () => {
        const none = cell().ConditionalFormat
        none.addNew(asList({ Operator: 9, Formula1: "0", StyleName: "Default" }))
        cell().ConditionalFormat = none
    }
    const clear = () => {
        const none = cell().ConditionalFormat
        none.clear()
        cell().ConditionalFormat = none
    }
    undoable(title, () => {
        stamp()
        clear()
        what()
        stamp()
        clear()
        leaveStep(title, () => {}, clear)
    })
    document().UndoManager.undo()
    document().UndoManager.redo()
}
// A cell near the cursor with no rule of its own, outside of `cells`.
function freeCell(cells) {
    const end = sheet().RangeAddress
    const start = ranges()[0].RangeAddress
    const taken = cell => cell.ConditionalFormat.Count > 0 || cells.queryIntersection(cell.RangeAddress).Count > 0
    for (const [column, row, right, down] of [[start.StartColumn, start.StartRow, 0, 1], [start.EndColumn, start.StartRow, 1, 0], [end.EndColumn, end.EndRow, 0, -1], [0, end.EndRow, 1, 0]])
        for (let i = 0; i < 60; ++i) {
            const x = column + i * right, y = row + i * down
            if (x > end.EndColumn || y > end.EndRow || y < 0) break
            const cell = sheet().getCellByPosition(x, y)
            if (!taken(cell)) return cell
        }
    return null
}

// What makes a new one of this kind, on the selected cell.
function make(rule, cells, aside) {
    const known = formats().map(format => format.ID)
    if (rule.kind === "scale" || rule.kind === "bar" || rule.kind === "icons") {
        const selected = document().CurrentSelection
        controller().select(aside)
        const [command, number] = rule.kind === "scale" ? ["ColorScale", rule.stops.length > 2 ? 0 : 6] : rule.kind === "bar" ? ["DataBar", 0] : ["IconSet", rule.set]
        dispatch(command + "FormatDialog", { IconSet: typed("short", number) })
        controller().select(selected)
    } else {
        sheet().ConditionalFormats.createByRange(cells)
        formats().find(format => !known.includes(format.ID)).createEntry(rule.kind === "date" ? 4 : 0, 0)
    }
    const made = formats().find(format => !known.includes(format.ID))
    fill(made[0], rule)
    made.Range = cells
}
function cellsOf(text) {
    const list = document().createInstance("com.sun.star.sheet.SheetCellRanges")
    for (const name of text.split(/[;~]/)) list.addRangeAddress(sheet().getCellRangeByName(name.trim()).RangeAddress, false)
    return list
}

// What was typed as LibreOffice's formulas have it: a number, a date, cells and names as they are, words between quotes.
function written(text) {
    const typed = text.trim()
    if (typed === "" || /^".*"$/.test(typed)) return typed
    if (typed.startsWith("=")) return typed.slice(1)
    const formatter = service("com.sun.star.util.NumberFormatter")
    formatter.attachNumberFormatsSupplier(document())
    try {
        const point = service("com.sun.star.i18n.LocaleData").getLocaleItem(document().CharLocale).decimalSeparator
        return String(formatter.convertStringToNumber(0, typed)).replace(".", point)
    } catch (e) {}
    return isRange(typed) || /[()+*\/&<>=]/.test(typed) || names().some(one => one.name.toLowerCase() === typed.toLowerCase()) ? typed : "\"" + typed.replace(/"/g, "\"\"") + "\""
}

// Puts a rule in the place of one of `rules`, or a new one where there is none. Says whether it could.
export function setRule({ rule, cells, format, entry, title }) {
    let places
    try {
        places = cellsOf(cells)
    } catch (e) {
        return false
    }
    // Every cell there is leaves none aside.
    if (places.RangeAddresses.some(a => a.EndRow - a.StartRow === sheet().RangeAddress.EndRow && a.EndColumn - a.StartColumn === sheet().RangeAddress.EndColumn))
        places = cellsOf(nameOf(Object.assign({}, sheet().RangeAddress, { EndRow: sheet().RangeAddress.EndRow - 1 })))
    const old = format === undefined ? null : formatOf(format)
    const aside = freeCell(places)
    if (!aside) return false
    const before = old && ruleOf(old[entry])
    const fits = before && before.kind === rule.kind && before.set === rule.set && before.stops?.length === rule.stops?.length
    change(title, aside, () => {
        if (fits) {
            fill(old[entry], rule)
            old.Range = places
        } else {
            make(rule, places, aside)
            if (old) drop(old, entry, aside)
        }
    })
    return true
}
// The selected cells go out of every rule.
export function clearRules({ title }) {
    const cells = document().CurrentSelection, aside = freeCell(cells)
    if (aside) change(title, aside, () => {
        const none = cells.ConditionalFormat
        none.clear()
        cells.ConditionalFormat = none
    })
}
export function removeRule({ format, entry, title }) {
    const old = formatOf(format), aside = freeCell(old.Range)
    change(title, aside, () => drop(old, entry, aside))
}
// One rule goes out of its format by making the others anew.
function drop(old, entry, aside) {
    const others = Array.from({ length: old.Count }, (_, i) => ruleOf(old[i])).filter((_, i) => i !== entry), cells = old.Range
    sheet().ConditionalFormats.removeByID(old.ID)
    for (const rule of others) make(rule, cells, aside)
}
