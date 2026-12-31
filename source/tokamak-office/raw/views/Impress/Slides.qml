// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The slides, by their numbers from 0: which there are, which are picked and what is done with those.
// While the masters are edited it is these that LibreOffice has as its slides.
QtObject {
    id: root

    property Office.OfficeDocument document
    readonly property int count: root.document?.parts ?? 0
    readonly property int current: root.document?.part ?? 0
    readonly property real ratio: root.size.height > 0 ? root.size.width / root.size.height : 16 / 9
    // { width, height } of a slide in 1/100 mm.
    readonly property var size: query.value?.size ?? ({ width: 28000, height: 15750 })
    readonly property string ratioText: {
        const known = [["16:9", 16 / 9], ["16:10", 1.6], ["4:3", 4 / 3], ["3:2", 1.5], ["1:1", 1], ["9:16", 9 / 16], ["3:4", 0.75], ["10:16", 0.625]].find(one => Math.abs(one[1] - root.ratio) < 0.01)
        return known ? known[0] : i18nc("the width and height of slides", "%1 × %2 cm", (root.size.width / 1000).toLocaleString(Qt.locale(), "f", 1), (root.size.height / 1000).toLocaleString(Qt.locale(), "f", 1))
    }
    readonly property bool masters: query.value?.masters ?? false
    // Of each: { name, title, hidden, layout, master, used }, the last of a master some slide has.
    readonly property var all: query.value?.slides ?? []
    readonly property var now: root.all[root.current] ?? ({})
    readonly property Office.OfficeQuery query: Office.OfficeQuery { document: root.document; script: "impress.slides"; follows: Office.OfficeQuery.Content }

    // The one edited is always among them.
    property var picked: [0]
    // Where a range picked with Shift starts.
    property int from: 0
    readonly property bool hidden: root.picked.every(at => root.all[at]?.hidden)
    // One at least stays, and the masters of slides do.
    readonly property bool removable: root.picked.length < root.count && !root.picked.some(at => root.all[at]?.used)
    // Some were copied, and can be put in.
    property bool copied: false

    onCurrentChanged: if (!root.moving && !root.picked.includes(root.current)) root.pick(root.current)
    // LibreOffice goes from slide to slide as it moves some: those stay picked until the new order is here.
    property bool moving: false
    onAllChanged: {
        if (!root.moving) return
        root.moving = false
        if (!root.picked.includes(root.current)) root.document.part = root.from
    }
    property int had: 0
    property int was: 0
    // Where a master will be put in: LibreOffice does not go there by itself.
    property int awaited: -1
    onCountChanged: {
        // LibreOffice goes to the first slide when it takes back one that was put in.
        const lost = root.count < root.had && root.current === 0 && root.was > 0
        root.had = root.count
        root.pick(lost ? Math.min(root.was - 1, root.count - 1) : root.awaited >= 0 ? root.awaited : root.current)
        root.awaited = -1
    }

    function pick(at, modifiers = Qt.NoModifier) {
        if (at < 0 || at >= root.count) return
        root.moving = false
        if (modifiers & Qt.ShiftModifier) {
            const first = Math.min(root.from, at), last = Math.max(root.from, at)
            root.picked = Array.from({ length: last - first + 1 }, (_, i) => first + i)
        } else if (modifiers & Qt.ControlModifier) {
            const others = root.picked.filter(one => one !== at), out = root.picked.includes(at) && others.length > 0
            root.picked = out ? others : [...others, at].sort((a, b) => a - b)
            root.from = at
            if (out) at = root.picked.includes(root.current) ? root.current : root.picked[0]
        } else {
            root.picked = [at]
            root.from = at
        }
        root.was = at
        root.document.part = at
    }
    function pickAll() { root.picked = Array.from({ length: root.count }, (_, i) => i) }

    function run(command, given = {}) {
        root.document.call("impress.settle", {})
        root.document.pickParts(root.picked)
        root.document.run(command, given)
    }
    // One after the slide edited, in a layout or in the one LibreOffice finds fit.
    function add(layout) {
        if (root.masters) {
            root.awaited = root.current + 1
            return root.ask("addMaster", {})
        }
        root.run("InsertPage", layout === undefined ? {} : { PageName: "", WhatLayout: layout, IsPageBack: true, IsPageObj: true })
    }
    function duplicate() { if (!root.masters) root.run("DuplicatePage") }
    function remove() {
        if (!root.removable) return
        if (root.masters) root.ask("removeMasters", { slides: root.picked, title: i18nc("@action:undo", "Delete Master") })
        else root.run("DeletePage")
    }
    function copy() { if (!root.masters) { root.run("CopySlide"); root.copied = true } }
    function cut() { if (root.removable && !root.masters) { root.copy(); root.remove() } }
    function paste() { if (root.copied && !root.masters) root.run("PasteSlide") }
    // Puts slides before the one that is `to` now.
    function place(slides, to) {
        const first = to - slides.filter(at => at < to).length
        if (root.masters || slides.every((at, i) => at === first + i)) return
        root.moving = true
        root.document.moveParts(slides, to)
        root.picked = slides.map((_, i) => first + i)
        root.from = first
    }
    function canMove(by) { return !root.masters && (by < 0 ? root.picked[0] > 0 : root.picked[root.picked.length - 1] < root.count - 1) }
    function move(by) { if (root.canMove(by)) root.place(root.picked, by < 0 ? root.picked[0] - 1 : root.picked[root.picked.length - 1] + 2) }
    function hide(hidden) { root.ask("hide", { slides: root.picked, hidden: hidden, title: hidden ? i18n("Hide Slide") : i18n("Show Slide") }) }
    function layOut(layout) { root.ask("layout", { slides: root.picked, layout: layout, title: i18nc("@action:undo", "Layout") }) }
    function setMaster(name) { root.ask("setMaster", { slides: root.picked, name: name, title: i18nc("@action:undo", "Master") }) }
    function rename(at, name) { root.ask("rename", { slide: at, name: name, title: i18n("Rename Slide") }) }
    function ask(what, given) { root.document.call("impress." + what, given, () => root.query.refresh()) }
}
