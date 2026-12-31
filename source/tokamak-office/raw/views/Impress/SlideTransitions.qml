// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How the slides picked come after the one before, for the row and the panel that change it.
QtObject {
    id: root

    required property Office.OfficeDocument document
    // By their numbers from 0.
    property var slides: [root.document.part]
    property bool active: false
    signal play()

    property var sets: []
    property var sounds: []
    // { type, subtype, direction, color, set, variant, duration, sound, loop, after }, null where the slides differ.
    readonly property var now: root.query.value ?? ({})
    readonly property var currentSet: root.sets.find(set => set.id === root.now.set) ?? null
    readonly property var currentVariant: root.currentSet?.variants.find(one => one.id === root.now.variant) ?? null
    // Whether slides that differ are picked.
    readonly property bool mixed: root.now.type === null || root.now.variant === null
    readonly property string currentId: root.mixed ? "mixed" : root.now.set ?? ""

    // None first, then every other by its name.
    readonly property var choices: [{ id: "", text: i18nc("no transition between slides", "None") }, ...root.sets.map(root.entryOf)]
    readonly property var sections: [
        { title: "", entries: root.choices.filter(one => one.group !== "exciting") },
        { title: i18nc("lively transitions between slides", "Exciting"), entries: root.choices.filter(one => one.group === "exciting") }
    ]
    function entryOf(set) { return { id: set.id, text: set.name, group: set.group, transition: root.usual(set) } }
    // The variant a transition starts with.
    function usual(set) {
        const wanted = { fade: "fade-smoothly", push: "push-left", cover: "cover-left", uncover: "uncover-left", wipe: "wipe-right", shape: "shape-circle", split: "split-vertical-out" }[set.id]
        return set.variants.find(one => one.id === wanted) ?? set.variants[0]
    }
    function pick(entry) {
        if (entry.id === root.now.set) return root.play()
        root.set({ variant: entry.transition?.id ?? "" }, entry.id ? i18nc("@action:undo", "Change Transition") : i18nc("@action:undo", "Remove Transition"))
    }
    function set(values, title) {
        root.document.call("transitions.set", { slides: root.slides, values: values, title: title }, answer => {
            root.query.expect(answer)
            if ("variant" in values && values.variant !== "") root.play()
        })
    }
    function setAfter(after) { root.set({ after: after }, i18nc("@action:undo", "Next Slide")) }
    function applyToAll() { root.document.call("transitions.spread", { from: root.slides[0], title: i18nc("@action:undo", "Apply Transition to All Slides") }) }

    readonly property Office.OfficeQuery query: Office.OfficeQuery {
        document: root.document
        script: "transitions.transition"
        arguments: ({ slides: root.slides })
        active: root.active
    }
    onActiveChanged: root.load()
    Component.onCompleted: root.load()
    property bool asked: false
    function load() {
        if (root.asked || !root.active) return
        root.asked = true
        root.document.call("transitions.presets", {}, answer => {
            root.sets = answer.sets
            root.sounds = answer.sounds
        })
    }
}
