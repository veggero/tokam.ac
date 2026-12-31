// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// Scenarios: different values for the same cells of a sheet, one set of them shown at a time.
// LibreOffice keeps each in a hidden sheet after the one it is of.

import { document, undoable } from "uno.mjs"
import { ranges, sheet } from "calc.mjs"

// Those of this sheet, whether there are cells for another, and the names that are taken.
export function list() {
    const all = sheet().Scenarios
    return { scenarios: [...all.ElementNames].map(name => ({ name, shown: all.getByName(name).IsActive })),
        ready: ranges().some(range => range.Rows.Count * range.Columns.Count > 1), taken: [...document().Sheets.ElementNames] }
}
export function add({ name, title }) {
    undoable(title, () => {
        sheet().Scenarios.addNewByName(name, ranges().map(range => range.RangeAddress), "")
        // Its frame comes out twice on tiles.
        document().Sheets.getByName(name).ShowBorder = false
    })
}
export function show({ name, title }) { undoable(title, () => sheet().Scenarios.getByName(name).apply()) }
export function remove({ name, title }) { undoable(title, () => sheet().Scenarios.removeByName(name)) }
