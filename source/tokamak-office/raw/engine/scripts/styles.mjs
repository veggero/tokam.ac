// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What is done to a style of any document: { family, name }.

import { document, dispatch, read, undoable } from "uno.mjs"

const familyNumbers = { CharacterStyles: 1, ParagraphStyles: 2, CellStyles: 2, FrameStyles: 4, PageStyles: 8, NumberingStyles: 16, TableStyles: 32 }
export function apply({ family, name }) {
    dispatch("StyleApply", { Template: read(document().StyleFamilies.getByName(family).getByName(name), "DisplayName", name), Family: familyNumbers[family] })
}
export function edit({ family, name }) {
    dispatch("EditStyle", { Param: read(document().StyleFamilies.getByName(family).getByName(name), "DisplayName", name), Family: familyNumbers[family] })
}
export function remove({ family, name }) {
    undoable("Delete Style", () => document().StyleFamilies.getByName(family).removeByName(name))
}
// A new style that looks as the selection does, on it.
export function add({ family, name }) {
    dispatch("StyleNewByExample", { Param: name, Family: familyNumbers[family] })
}
export function update({ family, name }) {
    dispatch("StyleUpdateByExample", { Param: name, Family: familyNumbers[family] })
}
