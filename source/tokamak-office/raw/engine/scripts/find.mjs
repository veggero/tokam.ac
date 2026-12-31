// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// How often something is in a document, and replacing all of it.
//   look: { text, matchCase, words, expression }

import { document, controller, undoable, supports, read } from "uno.mjs"

const spreadsheet = doc => supports(doc, "sheet.SpreadsheetDocument")
const presentation = doc => supports(doc, "presentation.PresentationDocument") || supports(doc, "drawing.DrawingDocument")

// What there is to search: a text is one, a spreadsheet the sheet on show, a presentation its slides.
function places(doc) {
    return spreadsheet(doc) ? [controller().ActiveSheet] : presentation(doc) ? [...doc.DrawPages] : [doc]
}

function descriptor(place, look) {
    const search = place.createSearchDescriptor()
    search.SearchString = look.text
    search.SearchCaseSensitive = !!look.matchCase
    search.SearchWords = !!look.words
    search.SearchRegularExpression = !!look.expression
    return search
}

// The cells of a search of a sheet, row after row.
function cells(found) {
    const all = []
    for (const range of found.RangeAddresses)
        for (let row = range.StartRow; row <= range.EndRow; row++)
            for (let column = range.StartColumn; column <= range.EndColumn; column++) all.push([row, column])
    return all.sort((a, b) => a[0] - b[0] || a[1] - b[1])
}

// Which of these the selection is, from 1; 0 for none.
function placeOf(found, count) {
    const selected = read(controller().Selection, 0)
    if (!selected || !("Text" in selected)) return 0
    for (let i = 0; i < count; i++) {
        const range = found.getByIndex(i)
        try {
            if (range.Text.compareRegionStarts(range, selected) === 0 && range.Text.compareRegionEnds(range, selected) === 0) return i + 1
        } catch (e) { /* in another text: a note, a header, a frame */ }
    }
    return 0
}

// { count, at }: at is the one selected, 0 when it is none of them or there are too many to look through.
export function count(look) {
    const doc = document()
    let count = 0, at = 0
    for (const place of places(doc)) {
        let found
        try { found = place.findAll(descriptor(place, look)) } catch (e) { return { count: 0, at: 0 } }
        if (!found) continue
        if (spreadsheet(doc)) {
            const all = cells(found), cell = read(controller(), "Selection")?.RangeAddress
            count = all.length
            at = cell ? all.findIndex(([row, column]) => row === cell.StartRow && column === cell.StartColumn) + 1 : 0
        } else {
            count += found.Count
            if (doc === place && count <= 300) at = placeOf(found, count)
        }
    }
    return { count, at }
}

// How many there were; one step of Undo.
export function replaceAll(look) {
    return undoable(look.title, () => {
        let count = 0
        for (const place of places(document())) {
            const search = descriptor(place, look)
            search.ReplaceString = look.with
            count += place.replaceAll(search)
        }
        return count
    })
}
