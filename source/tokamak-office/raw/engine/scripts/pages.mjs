// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// The paper a sheet is printed on. Lengths are in 1/100 mm.

import { document, leaveStep, undoable } from "uno.mjs"
import { extent, nameOf, ranges, shapes, sheet } from "calc.mjs"

function styleOf(name) { return document().StyleFamilies.PageStyles.getByName(name) }

export function page() {
    const here = sheet(), style = styleOf(here.PageStyle)
    return {
        width: style.Width, height: style.Height, landscape: style.IsLandscape, left: style.LeftMargin, right: style.RightMargin, top: style.TopMargin, bottom: style.BottomMargin,
        header: style.HeaderIsOn, footer: style.FooterIsOn, grid: style.PrintGrid, headings: style.PrintHeaders, across: style.CenterHorizontally, down: style.CenterVertically,
        // One of them holds: a size in percent, so many pages wide and tall, or so many pages.
        scale: style.PageScale, wide: style.ScaleToPagesX, tall: style.ScaleToPagesY, pages: style.ScaleToPages,
        printed: here.getPrintAreas().map(nameOf),
        rows: here.getPrintTitleRows(), columns: here.getPrintTitleColumns(),
    }
}
const scales = ["PageScale", "ScaleToPages", "ScaleToPagesX", "ScaleToPagesY"]
// LibreOffice keeps no step of Undo for the style of a page.
export function setPage({ values, title }) {
    const name = sheet().PageStyle, style = styleOf(name), before = {}
    for (const one of Object.keys(values).some(key => scales.includes(key)) ? [...Object.keys(values), ...scales] : Object.keys(values)) before[one] = style[one]
    const give = values => {
        const style = styleOf(name)
        for (const key in values) if (!scales.includes(key) || values[key]) style[key] = values[key]
    }
    give(values)
    leaveStep(title, () => give(before), () => give(values))
}

// What is printed of the sheet: the selected cells, these too, or everything.
export function setPrinted({ how, title }) {
    const here = sheet(), chosen = ranges().map(range => range.RangeAddress)
    undoable(title, () => here.setPrintAreas(how === "all" ? [] : how === "more" ? [...here.getPrintAreas(), ...chosen] : chosen))
}
// The rows or columns of the selected cells, again on every page.
export function repeat({ rows, on, title }) {
    const here = sheet(), chosen = ranges()[0].RangeAddress
    undoable(title, () => {
        if (rows) {
            if (on) here.setTitleRows(chosen)
            here.setPrintTitleRows(on)
        } else {
            if (on) here.setTitleColumns(chosen)
            here.setPrintTitleColumns(on)
        }
    })
}

// Where the pages begin, and which cells each has. LibreOffice prints none with nothing on it.
export function breaks() {
    const here = sheet(), style = styleOf(here.PageStyle), printed = here.getPrintAreas()
    const areas = printed.length ? printed : [extent({ selected: false })].map(([x, y, width, height]) => ({ StartColumn: x, StartRow: y, EndColumn: x + width - 1, EndRow: y + height - 1 }))
    const list = found => found.map(one => ({ at: one.Position, manual: one.ManualBreak }))
    const columns = list(here.getColumnPageBreaks()), rows = list(here.getRowPageBreaks())
    const cut = (all, first, last) => {
        const starts = [first, ...all.map(one => one.at).filter(at => at > first && at <= last)]
        return starts.map((start, i) => [start, (starts[i + 1] ?? last + 1) - 1])
    }
    // One list of what lists: the engine has no flatMap.
    const flat = (list, take) => [].concat(...list.map(take))
    const parts = flat(areas, area => {
        const across = cut(columns, area.StartColumn, area.EndColumn), down = cut(rows, area.StartRow, area.EndRow)
        return style.PrintDownFirst ? flat(across, x => down.map(y => [x, y])) : flat(down, y => across.map(x => [x, y]))
    })
    const drawn = shapes()
    const filled = ([x, y]) => {
        const cells = here.getCellRangeByPosition(x[0], y[0], x[1], y[1]), at = cells.Position, size = cells.Size
        return cells.queryContentCells(1023).Count > 0 || drawn.some(([from, by]) => from.X < at.X + size.Width && from.X + by.Width > at.X && from.Y < at.Y + size.Height && from.Y + by.Height > at.Y)
    }
    // Asking of each of thousands takes long, and a list that long has no gaps.
    const pages = parts.length > 1 && parts.length < 300 ? parts.filter(filled) : parts
    const within = (found, first, last) => found.filter(one => areas.some(area => one.at > area[first] && one.at <= area[last]))
    return { columns: within(columns, "StartColumn", "EndColumn"), rows: within(rows, "StartRow", "EndRow"), pages: pages.map(([x, y], i) => ({ number: (style.FirstPageNumber || 1) + i, x: x[0], y: y[0], width: x[1] - x[0] + 1, height: y[1] - y[0] + 1 })) }
}
// A page begins at another row or column; nowhere, its break goes.
export function moveBreak({ rows, from, to, title }) {
    const here = sheet(), lines = rows ? here.Rows : here.Columns
    undoable(title, () => {
        if (lines.getByIndex(from).IsManualPageBreak) lines.getByIndex(from).IsStartOfNewPage = false
        if (to >= 0) lines.getByIndex(to).IsStartOfNewPage = true
    })
}
