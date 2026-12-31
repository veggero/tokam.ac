// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import { controller, document, read, struct, supports, typed } from "uno.mjs"

// What a document says of itself. Moments are "2026-12-30T18:05:00", empty for none.
const written = ["Title", "Subject", "Author", "Description", "Publisher", "Rights"]
const two = number => String(number).padStart(2, "0")
const toText = at => at && at.Year ? `${at.Year}-${two(at.Month)}-${two(at.Day)}T${two(at.Hours ?? 0)}:${two(at.Minutes ?? 0)}:${two(at.Seconds ?? 0)}` : ""
function settings() { return document().createInstance("com.sun.star.document.Settings") }

const kinds = {
    text: { is: value => typeof value === "string", read: value => value, write: value => typed("string", String(value)) },
    number: { is: value => typeof value === "number", read: value => value, write: value => typed("double", Number(value)) },
    yesno: { is: value => typeof value === "boolean", read: value => value, write: value => typed("boolean", !!value) },
    date: {
        is: value => !!value && value.Year !== undefined,
        read: value => toText(value).slice(0, 10),
        write: value => { const [Year, Month, Day] = value.split("-").map(Number); return struct("util.DateTime", { Year, Month, Day }) },
    },
}
function counts() {
    const now = document(), said = {}
    for (const { Name, Value } of now.DocumentProperties.DocumentStatistics) said[Name] = Value
    if (supports(now, "sheet.SpreadsheetDocument")) return { sheets: now.Sheets.Count, cells: said.CellCount }
    if (now.DrawPages && !supports(now, "text.TextDocument")) return { slides: now.DrawPages.Count, objects: [...now.DrawPages].reduce((sum, page) => sum + page.Count, 0) }
    // The pages the document says it has are those of its last save.
    return { pages: read(controller(), "PageCount", said.PageCount), words: read(now, "WordCount", said.WordCount), characters: read(now, "CharacterCount", said.CharacterCount),
        dense: said.NonWhitespaceCharacterCount, paragraphs: read(now, "ParagraphCount", said.ParagraphCount), tables: said.TableCount, pictures: said.ImageCount }
}

export function get() {
    const said = document().DocumentProperties, own = said.UserDefinedProperties
    const texts = {}
    for (const name of written) texts[name] = [].concat(read(said, name, "")).join(", ")
    const custom = []
    for (const { Name } of own.PropertySetInfo.Properties) {
        const value = own.getPropertyValue(Name), kind = Object.keys(kinds).find(kind => kinds[kind].is(value))
        // A length of time, which only a macro makes, stays as it is.
        if (kind) custom.push({ name: Name, kind, value: kinds[kind].read(value) })
    }
    return {
        texts, custom, keywords: [...said.Keywords].join(", "),
        created: { when: toText(said.CreationDate), by: said.Author }, modified: { when: toText(said.ModificationDate), by: said.ModifiedBy },
        printed: { when: toText(said.PrintDate), by: said.PrintedBy }, seconds: said.EditingDuration, saves: said.EditingCycles,
        fonts: read(settings(), "EmbedFonts", null), counts: counts(),
    }
}

// Only what is given changes. With `forget`, who worked on it and for how long starts again.
export function set({ texts, keywords, custom, fonts, forget }) {
    const now = document(), said = now.DocumentProperties
    if (forget) said.resetUserData("")
    for (const name in texts ?? {}) said[name] = name === "Publisher" ? typed("[]string", texts[name] === "" ? [] : [texts[name]]) : texts[name]
    if (keywords !== undefined) said.Keywords = typed("[]string", keywords.split(",").map(word => word.trim()).filter(word => word !== ""))
    if (custom) {
        const own = said.UserDefinedProperties
        for (const { name } of get().custom) own.removeProperty(name)
        // 128: one that can be taken away again.
        for (const { name, kind, value } of custom) own.addProperty(name, 128, kinds[kind].write(value))
    }
    if (fonts !== undefined) {
        settings().EmbedFonts = fonts
        if (fonts) settings().EmbedOnlyUsedFonts = true
    }
    now.setModified(true)
}

// For a document that keeps the fonts it uses, before it is saved: LibreOffice counts the ones its styles name for
// Chinese, Hindi and the like as used, and those alone are 90 MB. They stay out while it has no letter of these scripts.
const scripts = {
    EmbedAsianScriptFonts: "[\\u1100-\\u11ff\\u2e80-\\u9fff\\ua960-\\ua97f\\uac00-\\ud7ff\\uf900-\\ufaff\\uff00-\\uffef\\U00020000-\\U0003ffff]",
    EmbedComplexScriptFonts: "[\\u0590-\\u109f\\u1780-\\u18af\\ufb1d-\\ufdff\\ufe70-\\ufefc]",
}
export function trimFonts() {
    const now = settings()
    if (!read(now, "EmbedFonts", false) || !read(now, "EmbedOnlyUsedFonts", false)) return
    const searched = supports(document(), "text.TextDocument") ? [document()] : [...(document().Sheets ?? document().DrawPages)]
    for (const name in scripts) {
        const used = searched.some(place => {
            const search = place.createSearchDescriptor()
            search.SearchRegularExpression = true
            search.SearchString = scripts[name]
            return !!place.findFirst(search)
        })
        if (read(now, name, used) !== used) now[name] = used
    }
}
