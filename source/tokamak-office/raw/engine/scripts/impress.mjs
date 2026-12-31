// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What the editor of presentations asks LibreOffice. Slides go by their numbers from 0.
import { asList, controller, dispatch, document, read, same, service, step, typed, undoable } from "uno.mjs"

const onMasters = () => read(controller(), "IsMasterPageMode", false)
const pages = () => onMasters() ? document().MasterPages : document().DrawPages
const pagesOf = slides => slides.filter(at => at >= 0 && at < pages().Count).map(at => pages().getByIndex(at))
const find = (page, pattern) => Array.from(page).find(shape => pattern.test(shape.ShapeType))
const isTitle = /presentation\.Title(Text)?Shape$/, isBody = /presentation\.(Outliner|Subtitle)Shape$/, isNotes = /presentation\.NotesShape$/
const written = shape => (shape && !read(shape, "IsEmptyPresentationObject", false) ? shape.String : "")

// The text being written is kept in its shape only once it is left.
export function settle() { dispatch("SelectObject") }

const looks = ["CharFontName", "CharHeight", "CharWeight", "CharPosture", "CharUnderline", "CharStrikeout", "CharColor", "CharBackColor", "CharEscapement", "CharKerning", "CharCaseMap", "CharShadowed", "CharContoured"]
const rowLooks = ["ParaAdjust", "ParaLineSpacing", "ParaTopMargin", "ParaBottomMargin", "ParaLeftMargin", "ParaFirstLineIndent", "NumberingLevel", "NumberingIsNumber"]
function spelled(text) {
    return Array.from(text).map(row => [rowLooks.map(name => read(row, name)), Array.from(row).map(part => [part.String, looks.map(name => read(part, name))])])
}
function writtenIn(shape) {
    if (!shape) return ""
    const model = shape.ShapeType.endsWith("TableShape") ? shape.Model : null, texts = []
    for (let row = 0; model && row < model.RowCount; ++row) for (let column = 0; column < model.ColumnCount; ++column) texts.push(model.getCellByPosition(column, row))
    return JSON.stringify((model ? texts : "getText" in shape ? [shape] : []).map(spelled))
}
// Undo or Redo. While a text is written LibreOffice does it there only, and stops at what was done before:
// when nothing has changed, the text is left, and it goes on. That is known only later, not in the call that does it.
const textHeld = () => writtenIn(controller().Selection?.getByIndex?.(0))
export function back({ command, writing }) {
    const before = writing ? textHeld() : ""
    dispatch(command, { [command]: typed("unsigned short", 1), Repair: true })
    return before
}
export function goOnBack({ command, before }) {
    if (textHeld() !== before) return
    const steps = () => document().UndoManager.getAllUndoActionTitles().length, had = steps()
    settle()
    // To leave a title that is still empty is a step too.
    if (command === "Undo" && steps() > had) back({ command: command })
    back({ command: command })
}

export function slides() {
    const all = Array.from(pages()), masters = onMasters()
    const inUse = masters ? Array.from(document().DrawPages).map(page => page.MasterPage.Name) : []
    return { masters: masters, size: { width: all[0].Width, height: all[0].Height }, slides: all.map(page => ({
        name: page.Name, title: masters ? page.Name : written(find(page, isTitle)).replace(/\s+/g, " ").trim(),
        hidden: !read(page, "Visible", true), layout: read(page, "Layout", -1), master: masters ? "" : page.MasterPage.Name, used: inUse.includes(page.Name),
    })) }
}

// Properties of slides as one step of Undo: the same for all, or by a function of each.
function setAll(targets, values, title) {
    const was = [], now = []
    for (const page of targets) {
        const wanted = typeof values === "function" ? values(page) : values
        for (const name in wanted) {
            was.unshift([page, name, [read(page, name, null)]])
            page[name] = wanted[name]
            now.push([page, name, [wanted[name]]])
        }
    }
    const modified = [document(), "setModified", [true]]
    document().setModified(true)
    step(title, [...was, modified], [...now, modified])
}
export function hide({ slides, hidden, title }) { setAll(pagesOf(slides), { Visible: !hidden }, title) }
export function rename({ slide, name, title }) {
    const page = pagesOf([slide])[0], shown = controller().CurrentPage
    // LibreOffice goes to the first slide when one gets a name.
    const calls = name => [[page, "Name", [name]], [controller(), "CurrentPage", [shown]]]
    const was = page.Name
    page.Name = name
    controller().CurrentPage = shown
    step(title, calls(was), calls(name))
}
export function layout({ slides, layout, title }) {
    undoable(title, () => slides.forEach(at => dispatch("AssignLayout", { WhatPage: at, WhatLayout: layout })))
}

// ---- masters

const pictures = {}
// Every master with a picture of it, as wide as asked in pixels.
export function masters({ width }) {
    const folder = service("com.sun.star.util.PathSubstitution").getSubstituteVariableValue("$(user)")
    const filter = service("com.sun.star.drawing.GraphicExportFilter")
    return Array.from(document().MasterPages).map((page, i) => {
        // Another name every time, as pictures are kept by it.
        const old = pictures[i], url = folder + "/master-" + i + "-" + Date.now() + ".png"
        filter.setSourceDocument(page)
        filter.filter(asList({ URL: url, FilterName: "PNG", FilterData: asList({ PixelWidth: width, PixelHeight: Math.round(width * page.Height / page.Width) }) }))
        const files = service("com.sun.star.ucb.SimpleFileAccess")
        if (old && files.exists(old)) files.kill(old)
        pictures[i] = url
        return { name: page.Name, picture: url }
    })
}
export function addMaster() { dispatch("InsertMasterPage") }
// LibreOffice's command for it does nothing.
export function removeMasters({ slides, title }) {
    const all = document().MasterPages
    undoable(title, () => pagesOf(slides).forEach(page => all.remove(page)))
}

export function setMaster({ slides, name, title }) {
    const master = Array.from(document().MasterPages).find(page => page.Name === name)
    if (master) setAll(pagesOf(slides), { MasterPage: master }, title)
}

// ---- what is at the foot of slides

const ofFoot = ["IsPageNumberVisible", "IsFooterVisible", "FooterText", "IsDateTimeVisible", "IsDateTimeFixed", "DateTimeText", "DateTimeFormat", "IsBackgroundObjectsVisible"]
// Null where they differ.
export function foot({ slides }) {
    const all = pagesOf(slides), out = {}
    for (const name of ofFoot) {
        const values = all.map(page => read(page, name, null))
        out[name] = values.every(value => value === values[0]) ? values[0] : null
    }
    return out
}
export function setFoot({ slides, values, title }) { setAll(slides ? pagesOf(slides) : Array.from(pages()), values, title) }

// ---- notes

// Text of an automatic color is white when the slide is dark, on the white page of its notes too: there it is black.
export function openNotes() {
    const styles = document().StyleFamilies, edited = document().isModified()
    for (const master of document().MasterPages) {
        const notes = styles.hasByName(master.Name) && styles.getByName(master.Name).getByName("notes")
        if (notes && notes.CharColor === -1 && read(master.Background, "FillStyle", "NONE") !== "NONE") notes.CharColor = 0
    }
    document().setModified(edited)
}
export function notes({ slide }) {
    const page = document().DrawPages.getByIndex(slide)
    return written(find(page.NotesPage, isNotes))
}
export function setNotes({ slide, text, title }) {
    const shape = find(document().DrawPages.getByIndex(slide).NotesPage, isNotes)
    if (!shape || written(shape) === text) return
    write(shape, () => rewrite(shape, text), title)
}

// Writes of the text of a shape only what changed, so that the rest keeps its looks.
function rewrite(shape, text) {
    if (read(shape, "IsEmptyPresentationObject", false)) { shape.String = text; return }
    const old = shape.String
    let from = 0, end = 0
    while (from < old.length && from < text.length && old[from] === text[from]) ++from
    while (end < old.length - from && end < text.length - from && old[old.length - 1 - end] === text[text.length - 1 - end]) ++end
    const cursor = shape.createTextCursor()
    cursor.gotoStart(false)
    advance(cursor, from, false)
    advance(cursor, old.length - end - from, true)
    cursor.String = text.slice(from, text.length - end)
}
// goRight takes a short.
function advance(cursor, by, holds) { for (; by > 0; by -= 30000) cursor.goRight(Math.min(by, 30000), holds) }
// LibreOffice has no Undo of what scripts write: a step puts the words and the levels back.
function write(shape, change, title) {
    const state = () => [[shape, "String", [shape.String]], ...Array.from(shape.Text).map(line => [line, "NumberingLevel", [typed("short", read(line, "NumberingLevel", 0))]])]
    const was = state()
    change()
    const modified = [document(), "setModified", [true]]
    document().setModified(true)
    step(title, [...was, modified], [...state(), modified])
}

// ---- the outline: the title of every slide, and the lines of its first text

export function outline() {
    return Array.from(document().DrawPages).map(page => {
        const body = find(page, isBody)
        return { title: written(find(page, isTitle)).replace(/\n/g, " "), titled: !!find(page, isTitle), body: !!body,
            lines: written(body) === "" ? [] : Array.from(body.Text).map(line => ({ text: line.String.replace(/\n/g, "\u000b"), level: Math.max(0, read(line, "NumberingLevel", 0)) })) }
    })
}
export function setTitle({ slide, text, title }) {
    const shape = find(document().DrawPages.getByIndex(slide), isTitle)
    if (shape && written(shape) !== text) write(shape, () => rewrite(shape, text), title)
}
// `lines` as outline() gives them.
export function setLines({ slide, lines, title }) {
    const shape = find(document().DrawPages.getByIndex(slide), isBody)
    if (!shape) return
    write(shape, () => {
        rewrite(shape, lines.map(line => line.text.replace(/\u000b/g, "\n")).join("\n"))
        let i = 0
        for (const line of shape.Text) {
            const level = lines[i++]?.level ?? 0
            if (read(line, "NumberingLevel", 0) !== level) line.NumberingLevel = level
        }
    }, title)
}

// { slide, text, x, y } of each comment, in the order LibreOffice tells them.
export function comments() {
    const on = []
    Array.from(document().DrawPages).forEach((slide, at) => {
        const all = slide.createAnnotationEnumeration()
        if (all.hasMoreElements()) hideMarks(slide)
        while (all.hasMoreElements()) {
            const one = all.nextElement()
            on.push({ slide: at, text: one.TextRange.String, x: one.Position.X, y: one.Position.Y })
        }
    })
    return on
}
// What LibreOffice draws for a comment is a shape, which is painted and selected like any other: the window has marks of its own.
function hideMarks(slide) {
    const changed = document().isModified()
    for (const shape of slide) if (shape.ShapeType.endsWith("AnnotationShape") && shape.Visible) shape.Visible = false
    if (!changed) document().setModified(false)
}
export function comment({ text }) {
    dispatch("InsertAnnotation", { Text: text })
    hideMarks(controller().CurrentPage)
    controller().select(null)
}
// Whose comments the ones written here are.
export function author() {
    const at = service("com.sun.star.configuration.ConfigurationProvider").createInstanceWithArguments("com.sun.star.configuration.ConfigurationAccess", typed("[]any", asList({ nodepath: "/org.openoffice.UserProfile/Data" })))
    return [at.getByName("givenname"), at.getByName("sn")].filter(name => name).join(" ")
}
