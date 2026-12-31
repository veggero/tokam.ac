// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick
import Office as Office

// Every key the application answers to, grouped by where it works. The
// Shortcuts that bind them, the key handlers that match them, the tooltips
// that mention them and Settings › Shortcuts all read this one list. The keys
// LibreOffice has for its own commands are in CommandKeys.
//
// Not StandardKeys: on Linux those stand for every key the platform lists,
// Delete for Ctrl+D as well, Undo for F14, and a Shortcut or a menu item binds
// only the first of them.
Office.KeyTable {
    id: map

    category: "Shortcuts"
    contexts: [
        { id: "window", title: i18n("Everywhere"), note: "", actions: [
            { id: "document.new", name: i18n("New document"), keys: ["Ctrl+N"] },
            { id: "document.open", name: i18n("Open"), keys: ["Ctrl+O"] },
            { id: "document.save", name: i18n("Save"), keys: ["Ctrl+S"] },
            { id: "document.saveAs", name: i18n("Save As"), keys: ["Ctrl+Shift+S"] },
            { id: "document.export", name: i18n("Export as PDF"), keys: ["Ctrl+Shift+E"] },
            { id: "document.print", name: i18n("Print"), keys: ["Ctrl+P"] },
            { id: "document.close", name: i18n("Close the document"), keys: ["Ctrl+W"] },
            { id: "document.next", name: i18n("Next open document"), keys: ["Ctrl+Tab"] },
            { id: "document.previous", name: i18n("Previous open document"), keys: ["Ctrl+Shift+Tab"] },
            { id: "document.menu", name: i18n("File menu"), keys: ["F10"] },
            { id: "command.find", name: i18n("Find a command"), keys: ["Ctrl+Shift+A", "Alt+/"] },
            { id: "app.settings", name: i18n("Settings"), keys: ["Ctrl+,"] },
            { id: "app.quit", name: i18n("Quit"), keys: ["Ctrl+Q"] },
            { id: "app.fullScreen", name: i18n("Full screen"), keys: ["F11"] },
            { id: "unwind", name: i18n("Cancel or step back"), keys: ["Escape"] } ] },
        { id: "edit", title: i18n("Documents"), note: "", actions: [
            { id: "edit.undo", name: i18n("Undo"), keys: ["Ctrl+Z"] },
            { id: "edit.redo", name: i18n("Redo"), keys: ["Ctrl+Shift+Z", "Ctrl+Y"] },
            { id: "edit.cut", name: i18n("Cut"), keys: ["Ctrl+X", "Shift+Del"] },
            { id: "edit.copy", name: i18n("Copy"), keys: ["Ctrl+C", "Ctrl+Ins"] },
            { id: "edit.paste", name: i18n("Paste"), keys: ["Ctrl+V", "Shift+Ins"] },
            { id: "edit.pasteText", name: i18n("Paste as plain text"), keys: ["Ctrl+Shift+V", "Ctrl+Alt+Shift+V"] },
            { id: "edit.find", name: i18n("Find"), keys: ["Ctrl+F"] },
            { id: "edit.findNext", name: i18n("Find next"), keys: ["F3", "Ctrl+G"] },
            { id: "edit.findPrevious", name: i18n("Find previous"), keys: ["Shift+F3", "Ctrl+Shift+G"] },
            { id: "edit.replace", name: i18n("Find and replace"), keys: ["Ctrl+H"] },
            { id: "edit.comment", name: i18n("Add a comment"), keys: ["Ctrl+Alt+C"] },
            { id: "view.nextPart", name: i18n("Next part of the window"), keys: ["F6"] },
            { id: "view.previousPart", name: i18n("Previous part of the window"), keys: ["Shift+F6"] },
            { id: "view.sidePanel", name: i18n("Side panel on or off"), keys: ["Ctrl+F5"] },
            { id: "view.navigator", name: i18n("Outline or slides on or off"), keys: ["Ctrl+Shift+F5"] },
            { id: "view.commands", name: i18n("Commands on or off"), keys: ["Ctrl+F1"] } ] },
        { id: "zoom", title: i18n("Zoom"), note: "", actions: [
            { id: "zoom.fit", name: i18n("Fit to view"), keys: ["Ctrl+0"] },
            { id: "zoom.actual", name: i18n("Actual size"), keys: ["Ctrl+Alt+0"] },
            { id: "zoom.in", name: i18n("Zoom in"), keys: ["Ctrl++", "Ctrl+="] },
            { id: "zoom.out", name: i18n("Zoom out"), keys: ["Ctrl+-"] } ] },
        { id: "sheets", title: i18n("Spreadsheets"), note: "", actions: [
            { id: "sheets.place", name: i18n("Go to a cell or a name"), keys: ["Ctrl+Shift+T"] } ] },
        { id: "slides", title: i18n("Presentations"), note: "", actions: [
            { id: "slides.present", name: i18n("Present from the first slide"), keys: ["F5"] },
            { id: "slides.presentHere", name: i18n("Present from this slide"), keys: ["Shift+F5"] },
            { id: "slides.new", name: i18n("New slide"), keys: ["Ctrl+M"] },
            { id: "slides.next", name: i18n("Next slide"), keys: ["PgDown"] },
            { id: "slides.previous", name: i18n("Previous slide"), keys: ["PgUp"] } ] },
        { id: "show", title: i18n("Slide show"), note: "", actions: [
            { id: "show.next", name: i18n("Next effect or slide"), keys: ["Right", "Down", "PgDown", "Space", "Return", "Enter", "N", "Forward", "Media Next"] },
            { id: "show.previous", name: i18n("Previous effect or slide"), keys: ["Left", "Up", "PgUp", "Backspace", "P", "Back", "Media Previous"] },
            { id: "show.nextSlide", name: i18n("Next slide, without its effects"), keys: ["Alt+PgDown"] },
            { id: "show.previousSlide", name: i18n("Previous slide, without its effects"), keys: ["Alt+PgUp"] },
            { id: "show.first", name: i18n("First slide"), keys: ["Home"] },
            { id: "show.last", name: i18n("Last slide"), keys: ["End"] },
            { id: "show.list", name: i18n("List of all slides"), keys: ["G", "Ctrl+S"] },
            { id: "show.black", name: i18n("Black screen"), keys: ["B", "."] },
            { id: "show.white", name: i18n("White screen"), keys: ["W", ","] },
            { id: "show.pause", name: i18n("Pause or go on"), keys: ["S", "+", "Media Play", "Toggle Media Play/Pause", "Media Pause"] },
            { id: "show.laser", name: i18n("Laser pointer"), keys: ["L", "Ctrl+L"] },
            { id: "show.pen", name: i18n("Pen"), keys: ["D", "Ctrl+P"] },
            { id: "show.eraser", name: i18n("Eraser"), keys: ["Ctrl+E"] },
            { id: "show.pointer", name: i18n("Plain pointer"), keys: ["A", "Ctrl+A"] },
            { id: "show.clear", name: i18n("Erase all drawings"), keys: ["E"] },
            { id: "show.swap", name: i18n("Swap displays"), keys: ["X"] },
            { id: "show.fullScreen", name: i18n("Full screen on or off"), keys: ["F", "F11"] },
            { id: "show.end", name: i18n("End the slide show"), keys: ["Escape", "-", "Media Stop"] } ] },
        { id: "settings", title: i18n("Settings window"), note: "", actions: [
            { id: "settings.search", name: i18n("Search the settings"), keys: ["Ctrl+F"] },
            { id: "settings.close", name: i18n("Close the window"), keys: ["Ctrl+W", "Escape"] } ] },
    ]

    // The groups whose keys work at the same time as each group's.
    readonly property var alongside: ({
        edit: ["zoom", "sheets", "slides"],
        zoom: ["edit", "sheets", "slides"],
        sheets: ["edit", "zoom"],
        slides: ["edit", "zoom"]
    })
    // The Settings window's keys meet each other and Quit, which works there too.
    function together(own, id, other) {
        const inSettings = other => map.groupOf[other] === "settings" || other === "app.quit"
        return own === "settings" ? inSettings(other)
             : own === "window" ? map.groupOf[other] !== "settings" || id === "app.quit"
             : [own, "window"].concat(map.alongside[own] ?? []).includes(map.groupOf[other])
    }

    // The keys that never reach a document of each kind, as this system spells them, for CommandCatalog.
    readonly property var takenKeys: [0, 1, 2].map(kind => {
        const only = { sheets: 1, slides: 2 }
        const contexts = map.contexts.filter(c => c.id !== "settings" && (only[c.id] ?? kind) === kind)
        return [].concat(...contexts.map(c => [].concat(...c.actions.filter(a => a.id !== "unwind").map(a => map.texts(a.id)))))
    })

    // The characters an action is bound to with Alt alone, which no button's mnemonic
    // may take: two shortcuts on one key fire neither.
    readonly property var altCharacters: {
        let out = []
        for (const id in map.byId)
            for (const k of map.keys(id)) {
                const m = typeof k === "string" ? /^Alt\+(.)$/i.exec(k) : null
                if (m && !out.includes(m[1].toUpperCase())) out.push(m[1].toUpperCase())
            }
        return out
    }
}
