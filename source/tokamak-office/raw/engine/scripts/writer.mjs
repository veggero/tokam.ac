// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import { asList, document, controller, dispatch, read, same, service, struct, supports, typed, undoable } from "uno.mjs"

function pageStyles() { return document().StyleFamilies.PageStyles }

// The paragraph the caret is in and the page it is on, for the side panel and the ruler. Lengths in 1/100 mm.
export function paragraph() {
    const cursor = controller().ViewCursor
    const pageName = read(cursor, "PageStyleName", "")
    const page = pageName !== "" ? pageStyles().getByName(pageName) : null
    const of = (name, otherwise) => read(cursor, name, otherwise)
    return {
        // In a table or a frame the ruler's lengths are not the page's.
        inBody: !read(cursor, "TextTable") && !read(cursor, "TextFrame"),
        style: of("ParaStyleName", ""), characterStyle: of("CharStyleName", ""), listStyle: of("NumberingStyleName", ""),
        above: of("ParaTopMargin", null), below: of("ParaBottomMargin", null),
        firstLine: of("ParaFirstLineIndent", null), left: of("ParaLeftMargin", 0), right: of("ParaRightMargin", 0),
        line: of("ParaLineSpacing", null), hyphenate: of("ParaIsHyphenation", null), keepWithNext: of("ParaKeepTogether", null),
        orphans: of("ParaOrphans", 0), widows: of("ParaWidows", 0), keepTogether: !of("ParaSplit", true),
        locale: of("CharLocale", null),
        tabs: of("ParaTabStops", []).filter(t => t.Alignment !== "DEFAULT").map(t => ({ at: t.Position, align: t.Alignment })),
        page: page ? {
            style: page.Name, name: page.DisplayName, width: page.Width, height: page.Height, landscape: page.IsLandscape,
            left: page.LeftMargin, right: page.RightMargin, top: page.TopMargin, bottom: page.BottomMargin,
            columns: Math.max(1, page.TextColumns.ColumnCount), gap: page.TextColumns.AutomaticDistance ?? 0, mirrored: page.PageStyleLayout === "MIRRORED",
            header: page.HeaderIsOn, footer: page.FooterIsOn,
        } : null,
    }
}

// Sets properties of the paragraphs selected, or of the caret's.
export function setParagraph({ values, title }) {
    const cursor = controller().ViewCursor
    undoable(title ?? "Paragraph", () => {
        for (const name in values) {
            const value = values[name]
            if (name === "ParaLineSpacing") cursor.ParaLineSpacing = struct("style.LineSpacing", value)
            else if (name === "CharLocale") setLocale(cursor, value)
            else if (name === "ParaTabStops") cursor.ParaTabStops = value.map(t => struct("style.TabStop", { Position: t.at, Alignment: t.align, DecimalChar: ".", FillChar: " " }))
            else cursor[name] = value
        }
    })
    return paragraph()
}
function setLocale(cursor, name) {
    const [language, country] = name.split("-")
    const locale = struct("lang.Locale", { Language: language, Country: country ?? "" })
    if (cursor.String !== "" || !cursor.Text) cursor.CharLocale = locale
    else {
        const whole = cursor.Text.createTextCursorByRange(cursor)
        whole.gotoStartOfParagraph(false)
        whole.gotoEndOfParagraph(true)
        whole.CharLocale = locale
    }
}

// The page style of the page the caret is on: margins, size, columns…
export function setPage({ values, columns, title }) {
    const page = pageStyles().getByName(controller().ViewCursor.PageStyleName)
    undoable(title ?? "Page", () => {
        for (const name in values) page[name] = values[name]
        if (columns) {
            const layout = page.TextColumns
            layout.setColumnCount(columns.count)
            layout.AutomaticDistance = columns.gap ?? 500
            page.TextColumns = layout
        }
    })
    return paragraph()
}

// The styles of a family, as a list shows them; only the ones in use and the usual ones unless `all`.
const usual = { ParagraphStyles: ["Title", "Subtitle", "Heading 1", "Heading 2", "Heading 3", "Text body", "Standard", "Quotations", "Caption"],
    CharacterStyles: ["Emphasis", "Strong Emphasis", "Internet link", "Source Text", "Citation"], NumberingStyles: ["List 1", "Numbering 123", "Numbering abc", "Numbering IVX"],
    PageStyles: ["Standard", "First Page", "Landscape", "Envelope"], FrameStyles: ["Frame", "Graphics", "Labels"], TableStyles: ["Default Style", "Academic", "Box List Blue", "Elegant", "Financial", "Simple Grid Rows"] }
export function styles({ family, all }) {
    const families = document().StyleFamilies
    if (!families.hasByName(family)) return []
    const out = []
    for (const style of families.getByName(family)) {
        const name = style.Name
        const place = usual[family]?.indexOf(name) ?? -1
        const own = read(style, "isUserDefined") ? style.isUserDefined() : false
        if (!all && place < 0 && !own && !style.isInUse()) continue
        // Asked for its looks, a style that is not there yet is made; with these LibreOffice then writes tabs of 20 cm into Word's files.
        const looks = (name === "Hanging indent" || name === "List Indent") && !style.isInUse() ? families.getByName(family).getByName("Text body") : style
        if (read(looks, "Hidden", false)) continue
        const entry = { name: name, text: read(style, "DisplayName", name), own: own, place: place < 0 ? 100 : place }
        if (family === "ParagraphStyles" || family === "CharacterStyles") {
            entry.font = read(looks, "CharFontName", "")
            entry.height = read(looks, "CharHeight", 0)
            entry.weight = read(looks, "CharWeight", 100)
            entry.italic = read(looks, "CharPosture", "NONE") !== "NONE"
            entry.color = read(looks, "CharColor", -1)
            entry.level = read(looks, "OutlineLevel", 0)
        }
        out.push(entry)
    }
    return out.sort((a, b) => a.place - b.place || (a.level || 99) - (b.level || 99) || a.text.localeCompare(b.text))
}

// [{ text, number, level, mark, page, y }] of the headings in order, `y` from the top of the first page in 1/100 mm.
// Only the caret knows what page a place is on: it visits each heading and comes back before anything is told of it.
// Not while a table, a picture or the like is what is selected, which would not come back: then the pages are as before.
let places = new Map()
function outlineNames() {
    const links = document().Links
    if (!links.hasByName("Headings")) return []
    return links.getByName("Headings").ElementNames.map((mark, index) => {
        const number = mark.match(/^(\d+\.)+/)?.[0] ?? ""
        return { index: index, mark: mark, number: number.replace(/\.$/, ""), level: Math.max(1, number.split(".").length - 1), text: mark.slice(number.length).replace(/\|outline$/, "") }
    })
}
export function outline() {
    const headings = outlineNames()
    visitHeadings(headings)
    for (const heading of headings) Object.assign(heading, places.get(heading.mark) ?? { page: 0, y: -1 })
    return headings.filter(heading => !heading.deleted)
}
// The paragraphs of a style with a level, a style after the other.
function headingRanges() {
    const ranges = []
    for (const style of document().StyleFamilies.getByName("ParagraphStyles")) {
        // In this order, as in styles(): asked for its level, a style that is not there yet is made.
        if (!style.isInUse() || !(read(style, "OutlineLevel", 0) > 0)) continue
        const search = document().createSearchDescriptor()
        search.SearchStyles = true
        search.SearchString = style.Name
        for (const range of document().findAll(search)) ranges.push(range)
    }
    return ranges
}
// The headings of the text itself in order: [{ range, level }].
function chapters() {
    const text = document().Text
    return headingRanges().filter(range => same(range.Text, text)).sort((a, b) => text.compareRegionStarts(b, a))
        .map(range => ({ range: range, level: range.OutlineLevel }))
}
// The one the outline has at `index`, there being others in frames and tables.
function chapterAt(list, index) {
    const names = outlineNames(), text = names[index].text
    const before = names.slice(0, index).filter(other => other.text === text).length
    return list.map((chapter, i) => i).filter(i => list[i].range.String === text)[before] ?? -1
}
// Whether each of `ranges` is in what a recorded change deletes.
function deleted(ranges) {
    const text = document().Text
    const cuts = document().Redlines.createEnumeration()
    const all = []
    while (cuts.hasMoreElements()) {
        const cut = cuts.nextElement()
        const start = read(cut, "RedlineStart"), end = read(cut, "RedlineEnd")
        if (cut.RedlineType === "Delete" && start && end && same(start.Text, text)) all.push([start, end])
    }
    return ranges.map(range => same(range.Text, text) && all.some(([start, end]) => text.compareRegionStarts(start, range) >= 0 && text.compareRegionStarts(range, end) > 0))
}
// Past what is under it.
function endOf(list, index) {
    const end = list.findIndex((chapter, i) => i > index && chapter.level <= list[index].level)
    return end < 0 ? list.length : end
}
// A heading and what is under it go before another one, or after all: `to` is its index, or `by` -1 or 1 for a chapter.
export function moveHeading({ index, to, by }) {
    const list = chapters(), from = chapterAt(list, index)
    if (from < 0) return
    const end = endOf(list, from), level = list[from].level
    let before = to === undefined ? -1 : to >= outlineNames().length ? list.length : chapterAt(list, to)
    if (by < 0) before = list.map((chapter, i) => i < from && chapter.level <= level).lastIndexOf(true)
    else if (by > 0) before = end >= list.length ? -1 : list[end].level < level ? end + 1 : endOf(list, end)
    if (before < 0 || (before >= from && before <= end)) return
    undoable("Move Heading", () => {
        const text = document().Text
        // A last paragraph has no end to take or to come after: it gets one for the while.
        const last = end === list.length || before === list.length
        if (last) text.insertControlCharacter(text.End, 0, false)
        const taken = text.createTextCursorByRange(list[from].range.Start)
        taken.gotoRange(end < list.length ? list[end].range.Start : text.End, true)
        const target = text.createTextCursorByRange(before < list.length ? list[before].range.Start : text.End)
        const view = controller()
        view.select(taken)
        const held = view.getTransferable()
        // Without the start of what follows, which would be taken for a part of it in a recorded change.
        const cut = text.createTextCursorByRange(taken.Start)
        if (cut.goLeft(1, false)) {
            const end = text.createTextCursorByRange(taken.End)
            end.goLeft(1, false)
            cut.gotoRange(end, true)
            view.select(cut)
        }
        dispatch("Delete")
        placeCaret(target)
        view.insertTransferable(held)
        if (last) {
            const rest = text.createTextCursorByRange(text.End)
            rest.gotoStartOfParagraph(true)
            if (rest.String === "") {
                rest.goLeft(1, true)
                rest.String = ""
            }
        }
        const moved = chapters()[before > from ? before - (end - from) : before]
        if (moved) placeCaret(moved.range.Start)
    })
}
// One level up or down, with what is under it.
export function levelHeading({ index, by }) {
    const list = chapters(), from = chapterAt(list, index)
    if (from < 0) return
    const rules = document().ChapterNumberingRules
    const taken = list.slice(from, endOf(list, from))
    if (taken.some(chapter => chapter.level + by < 1 || chapter.level + by > rules.Count)) return
    undoable("Heading Level", () => {
        for (const chapter of taken) {
            const style = rules[chapter.level + by - 1].find(value => value.Name === "HeadingStyleName")?.Value
            if (style) chapter.range.ParaStyleName = style
        }
    })
}
// Not by the caret's own gotoRange: that leaves an empty selection there, which grows when the caret moves on.
function placeCaret(range) {
    const at = range.Text.createTextCursorByRange(range)
    if (at.isCollapsed()) at.collapseToStart()
    controller().select(at)
}
function visitHeadings(headings) {
    const cursor = controller().ViewCursor
    const text = read(cursor, "Text")
    if (!text || !supports(controller().Selection, "text.TextRanges")) return
    // One header is on many pages: the caret would come back to another of them.
    if (text.ImplementationName === "SwXHeadFootText") return
    const ranges = headingRanges()
    const back = text.createTextCursorByRange(cursor)
    const seen = [], tops = new Map()
    // LibreOffice counts from the margin of the first page, under the border it leaves over it (284 twips).
    const top = style => {
        if (!tops.has(style)) tops.set(style, document().StyleFamilies.getByName("PageStyles").getByName(style).TopMargin + 501)
        return tops.get(style)
    }
    const gone = deleted(ranges)
    ranges.forEach((range, i) => {
        cursor.gotoRange(range.Start, false)
        seen.push({ text: range.String, page: cursor.Page, y: cursor.Position.Y + top(cursor.PageStyleName), deleted: gone[i] })
    })
    placeCaret(back)
    seen.sort((a, b) => a.y - b.y)
    places = new Map()
    for (const heading of headings) {
        const at = seen.findIndex(place => place.text === heading.text)
        if (at >= 0) places.set(heading.mark, seen.splice(at, 1)[0])
    }
}
// Into the table just inserted: LibreOffice leaves the caret after it.
export function enterTable() {
    const cursor = controller().ViewCursor
    if (!read(cursor, "TextTable")) cursor.goLeft(1, false)
    const table = read(cursor, "TextTable")
    if (table) placeCaret(table.getCellByName("A1").Start)
}
export function goTo({ mark }) { dispatch("JumpToMark", { Bookmark: "#" + mark }) }

// Where `text` is, with the words around it: { count, found: [{ before, match, after }] }, the first `most` of them.
function everywhere(text, matchCase) {
    const search = document().createSearchDescriptor()
    search.SearchString = text
    search.SearchCaseSensitive = !!matchCase
    return document().findAll(search)
}
export function search({ text, most }) {
    if (!text) return { count: 0, found: [] }
    const all = everywhere(text)
    const count = all.Count, found = []
    for (let i = 0; i < Math.min(count, most ?? 200); ++i) {
        const range = all[i]
        const before = range.Text.createTextCursorByRange(range.Start), after = range.Text.createTextCursorByRange(range.End)
        before.goLeft(24, true)
        after.goRight(60, true)
        found.push({ before: before.String.split("\n").pop(), match: range.String, after: after.String.split("\n")[0] })
    }
    return { count: count, found: found }
}
export function selectFound({ text, index }) {
    const all = everywhere(text)
    if (index < all.Count) controller().select(all[index])
}

// The languages there is a dictionary for, as "en-GB".
export function languages() {
    const services = service("com.sun.star.linguistic2.LinguServiceManager")
    return services.getAvailableLocales("com.sun.star.linguistic2.SpellChecker").map(l => l.Country ? l.Language + "-" + l.Country : l.Language).sort()
}

// How many changes are recorded.
export function changes() {
    const all = document().Redlines
    let count = 0
    const each = all.createEnumeration()
    while (each.hasMoreElements()) { each.nextElement(); ++count }
    return count
}

// How the text is shown: the options of the view, by our names.
const options = { pageless: "ShowOnlineLayout", marks: "ShowNonprintingCharacters", tableBoundaries: "ShowTableBoundaries",
    hidden: "ShowHiddenParagraphs", fieldNames: "ShowFieldCommands", grid: "IsRasterVisible" }
export function viewOptions() {
    const settings = controller().ViewSettings
    const out = {}
    for (const name in options) out[name] = read(settings, options[name], null)
    return out
}
// `width`: how wide the text is to be without pages, in pixels at 100%.
export function setViewOptions({ values, width }) {
    // LibreOffice takes a text without pages for a change of the document.
    const edited = document().isModified(), settings = controller().ViewSettings
    for (const name in values ?? {}) settings[options[name]] = values[name]
    if (width || values?.pageless === false) bridge.keepWidth(width ?? 0)
    if (width) {
        // It is as wide as LibreOffice's own window, which nobody sees, with a border of 21 pixels around. That is looked at
        // again as the zoom changes, and the lines as the pages go.
        controller().Frame.ContainerWindow.setPosSize(0, 0, width - 21, 600, 15)
        for (const zoom of [99, 100]) settings.ZoomValue = zoom
        for (const on of [false, true]) {
            settings.ShowOnlineLayout = on
            // Lays all of the text out now, where it would else go on a little at a time.
            document().refresh()
        }
    }
    if (!edited) document().setModified(false)
    return viewOptions()
}

// A formula in the text: its StarMath words. `insertFormula` puts one at the caret and selects it.
function formulaObject() {
    const selection = controller().Selection
    const object = selection && supports(selection, "text.TextEmbeddedObject") ? selection : null
    const inside = object ? read(object, "Component") : null
    return inside && supports(inside, "formula.FormulaProperties") ? object : null
}
function write(object, text) {
    object.Component.Formula = text
    // It is as large as what it was before, until told.
    object.ExtendedControlOverEmbeddedObject.update()
}
export function readFormula() {
    const object = formulaObject()
    return object ? { formula: object.Component.Formula } : null
}
export function setFormula({ text }) {
    const object = formulaObject()
    if (object) write(object, text)
}
export function insertFormula({ text }) {
    undoable("Insert Formula", () => {
        const cursor = controller().ViewCursor
        const object = document().createInstance("com.sun.star.text.TextEmbeddedObject")
        object.CLSID = "078B7ABA-54FC-457F-8551-6147e776a997"
        object.AnchorType = "AS_CHARACTER"
        cursor.Text.insertTextContent(cursor, object, false)
        write(object, text)
        controller().select(object)
    })
}

// A table of contents at the caret, made as LibreOffice makes one by default.
export function insertContents({ title }) {
    undoable("Table of Contents", () => {
        const cursor = controller().ViewCursor
        const index = document().createInstance("com.sun.star.text.ContentIndex")
        index.Title = title
        index.CreateFromOutline = true
        index.IsProtected = true
        cursor.Text.insertTextContent(cursor, index, false)
        index.update()
    })
}

// Another picture where the selected one is, as wide as it was. LibreOffice has a command for it, which in a text only
// works in windows of its own.
export function replacePicture({ url, title }) {
    const object = controller().Selection
    if (!supports(object, "text.TextGraphicObject")) return
    const graphic = service("com.sun.star.graphic.GraphicProvider").queryGraphic(asList({ URL: url }))
    if (!graphic) throw new Error("not a picture: " + url)
    const size = read(graphic, "Size100thMM"), pixels = read(graphic, "SizePixel")
    const ratio = size?.Width ? size.Height / size.Width : pixels?.Width ? pixels.Height / pixels.Width : 0
    undoable(title, () => {
        object.Graphic = graphic
        if ("GraphicCrop" in object) object.GraphicCrop = struct("text.GraphicCrop")
        const now = object.Size
        if (ratio) object.setSize(struct("awt.Size", { Width: now.Width, Height: Math.max(1, Math.round(now.Width * ratio)) }))
    })
}

// How the headings are numbered, a level after the other: `kind` one of style.NumberingType, `shown` how many levels the number has.
export function headingNumbers() {
    return Array.from(document().ChapterNumberingRules).map(level => {
        const of = (name, otherwise) => level.find(value => value.Name === name)?.Value ?? otherwise
        return { kind: of("NumberingType", 5), before: of("Prefix", ""), after: of("Suffix", ""), shown: of("ParentNumbering", 1), from: of("StartWith", 1), style: of("HeadingStyleName", "") }
    })
}
export function setHeadingNumbers({ levels }) {
    const rules = document().ChapterNumberingRules
    const was = Array.from(rules)
    // Not by struct(): what it gives back is a number, no longer a short, and then LibreOffice takes it for 0.
    const value = (name, what) => ({ __type: "com.sun.star.beans.PropertyValue", Name: name, Value: what })
    undoable("Heading Numbering", () => levels.forEach((level, i) => rules.replaceByIndex(i, [
        value("NumberingType", typed("short", level.kind)), value("Prefix", level.before), value("Suffix", level.after),
        value("ParentNumbering", typed("short", level.shown)), value("StartWith", typed("short", level.from)),
        // A space, where there was nothing between the number and the words, as there is no number at first.
        ...(level.kind !== 5 && was[i].find(old => old.Name === "LabelFollowedBy")?.Value === 2 ? [value("LabelFollowedBy", typed("short", 1))] : []),
    ])))
}
