// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// Formulas of LibreOffice Math lying on a sheet or a slide: the words they are written in.

import { controller, dispatch, document, leaveStep, read, same, undoable } from "uno.mjs"
import { chosen, isFormula, isSlides, math, page, select, size, toLength, toMiddle } from "objects.mjs"

function selected() {
    const all = chosen()
    return all.length === 1 && isFormula(all[0]) ? all[0] : null
}
function write(shape, text, times) {
    shape.Model.Formula = text
    const now = shape.EmbeddedObject.getVisualAreaSize(1)
    shape.Size = size(toLength(now.Width) * times, toLength(now.Height) * times)
}
// As large as what it was before.
function rewrite(shape, text) { write(shape, text, Math.min(20, Math.max(0.5, shape.Size.Height / Math.max(1, toLength(shape.EmbeddedObject.getVisualAreaSize(1).Height))))) }

export function readFormula() {
    const shape = selected()
    return shape ? { formula: shape.Model.Formula } : null
}
export function setFormula({ text, title }) {
    const shape = selected()
    if (!shape || shape.Model.Formula === text) return
    const before = shape.Model.Formula, at = shape.ZOrder, masters = read(controller(), "IsMasterPageMode", false)
    const pages = () => masters ? document().MasterPages : document().DrawPages
    const on = isSlides() ? Array.from(pages()).findIndex(one => same(one, page())) : controller().ActiveSheet.RangeAddress.Sheet
    rewrite(shape, text)
    const again = words => rewrite(pages().getByIndex(on).getByIndex(at), words)
    leaveStep(title, () => again(before), () => again(text))
}
// At the cursor of a sheet, in the middle of a slide.
export function insertFormula({ text, title }) {
    undoable(title, () => {
        if (isSlides()) {
            dispatch("InsertMath")
            const all = page(), shape = all.getByIndex(all.Count - 1)
            // As large as the text of a slide: LibreOffice Math writes at 12 points.
            write(shape, text, 2.5)
            toMiddle(shape)
            return select(shape)
        }
        const shape = document().createInstance("com.sun.star.drawing.OLE2Shape")
        shape.CLSID = math
        shape.Position = document().CurrentSelection.Position
        page().add(shape)
        write(shape, text, 1)
        controller().select(shape)
    })
}
