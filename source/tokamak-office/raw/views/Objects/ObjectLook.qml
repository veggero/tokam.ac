// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How the objects selected look, by LibreOffice's own names of their properties: `now` has null where they
// differ, and lacks what none of them has. What is dragged is set as it goes, and is one step of Undo.
QtObject {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    property bool active: true
    // What tells and sets it, with what it is to be given: "background" does the same for what is behind slides.
    property string script: "objects"
    property var given: ({})
    property int follows: Office.OfficeQuery.Place
    readonly property var now: query.value ?? ({})
    readonly property int count: root.now.count ?? 0
    // "shape", "text", "line", "connector", "measure", "picture", "table", "chart", "object", "media", "group", "solid", or "mixed".
    readonly property string kind: root.now.kind ?? ""
    // The kinds of all there is, in groups too.
    readonly property var parts: root.now.parts ?? []

    readonly property Office.OfficeQuery query: Office.OfficeQuery { document: root.document; script: root.script + ".look"; arguments: root.given; follows: root.follows; active: root.active }
    function refresh() { root.query.refresh() }
    function run(command) { root.document.run(command) }

    property bool dragging: false
    onDraggingChanged: root.send()
    // What is still to be told: only the last of what is dragged matters.
    property var waiting: null
    property string title
    property bool busy: false
    property bool unsettled: false

    // `values` by their names; a struct may be given in part, and keeps the rest.
    function set(values, title) {
        const shown = {}, next = Object.assign({}, root.waiting)
        for (const name in values) {
            const value = values[name], struct = value !== null && typeof value === "object" && !Array.isArray(value)
            shown[name] = struct && root.now[name] ? Object.assign({}, root.now[name], value) : value
            next[name] = struct && next[name] ? Object.assign({}, next[name], value) : value
        }
        root.query.expect(shown)
        root.waiting = next
        root.title = title
        root.send()
    }
    function send() {
        if (root.busy) return
        if (root.waiting) {
            const values = root.waiting
            root.waiting = null
            root.unsettled = root.dragging
            root.ask("set", { values: values, title: root.title, live: root.dragging })
        } else if (root.unsettled && !root.dragging) {
            root.unsettled = false
            root.ask("settle", {})
        }
    }
    function ask(what, given) {
        root.busy = true
        root.document.call(root.script + "." + what, Object.assign({}, root.given, given), () => {
            root.busy = false
            root.send()
            if (!root.busy && !root.dragging) root.refresh()
        })
    }
}
