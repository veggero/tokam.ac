// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import Office as Office

// Actions with the keys that run them, and the keys chosen instead in
// Settings › Shortcuts.
QtObject {
    id: map

    // The groups of actions: [{ id, title, note, actions: [{ id, name, keys }] }].
    // An action's `keys` are portable strings, the first being the one a tooltip
    // names. `held` marks a key that works while held down, `range` several in a
    // row that cannot be changed.
    property var contexts: []
    // Where the settings keep the keys chosen.
    property string category
    // Said of a key that `names`, whose keys are not changed here, have already.
    function fixedText(key, names) { return i18n("%1 is used by %2, which cannot be changed. Choose another key.", key, names) }

    readonly property var byId: {
        let m = {}
        for (const c of map.contexts) for (const a of c.actions) m[a.id] = a
        return m
    }

    // The bindings chosen in Settings › Shortcuts, { id: [portable strings] },
    // over the defaults above.
    readonly property Settings custom: Settings {
        category: map.category
        property var overrides: ({})
    }
    function chosen(id) { return map.custom.overrides[id] }
    function isCustom(id) { return map.chosen(id) !== undefined }
    // Puts `id` back on its default keys; with `take`, off every action that
    // has one of them since (resetConflicts), which would leave it doing nothing.
    function resetKeys(id, take) {
        let o = Object.assign({}, map.custom.overrides)
        if (take)
            for (const c of map.resetConflicts(id))
                for (const other of c.ids)
                    map.put(o, other, (o[other] ?? map.keys(other)).filter(k => map.textOf(k) !== c.key))
        delete o[id]
        map.custom.overrides = o
    }
    // The default keys of `id` that other actions have taken where it works,
    // as `{ key, ids }`: put back, each would do nothing.
    function resetConflicts(id) { return map.conflictsOf(id, map.defaultTexts(id)) }
    // Every action back on its default keys.
    function resetAll() { map.custom.overrides = {} }
    // How many actions have keys chosen in Settings: those of an action gone since are not one.
    readonly property int changedCount: Object.keys(map.byId).filter(id => map.isCustom(id)).length

    // `keys` written into the overrides `o` for `id`: dropped when they are its defaults.
    function put(o, id, keys) {
        if (Office.KeyText.texts(keys).join("\n") === map.defaultTexts(id).join("\n")) delete o[id]
        else o[id] = keys
    }
    function textOf(portable) { return Office.KeyText.texts([portable])[0] ?? "" }

    // Puts `portable` in place `slot` of `id`'s keys, or after the last for a
    // slot past them; with `take`, off every action it would otherwise share
    // the key with where both work, which would leave it doing nothing.
    function setKey(id, slot, portable, take) {
        const text = map.textOf(portable)
        let o = Object.assign({}, map.custom.overrides)
        let mine = map.keys(id).slice()
        if (slot < mine.length) mine[slot] = portable
        else mine.push(portable)
        mine = mine.filter((k, i) => mine.findIndex(m => map.textOf(m) === map.textOf(k)) === i)
        if (take)
            for (const other of map.conflicts(id, text))
                map.put(o, other, map.keys(other).filter(k => map.textOf(k) !== text))
        map.put(o, id, mine)
        map.custom.overrides = o
    }
    // Takes the key in place `slot` off `id`, leaving it the rest, or none.
    function removeKey(id, slot) {
        let o = Object.assign({}, map.custom.overrides)
        map.put(o, id, map.keys(id).filter((k, i) => i !== slot))
        map.custom.overrides = o
    }

    // Whether a press means the action `other` as well where `id` works, `own` being the group of `id`.
    function together(own, id, other) { return true }
    // The actions, as `{ id, name, range }`, other than `id` that a press of
    // the key `text` (as this system spells it) means where `id` works.
    function sharing(id, text) {
        const own = map.groupOf[id] ?? ""
        return (map.byText[text] ?? []).filter(a => a.id !== id && map.together(own, id, a.id))
    }
    // The group of each action's id.
    readonly property var groupOf: {
        let m = {}
        for (const c of map.contexts) for (const a of c.actions) m[a.id] = c.id
        return m
    }
    // The actions bound to each key, as this system spells it.
    readonly property var byText: {
        let m = {}
        for (const c of map.contexts)
            for (const a of c.actions)
                for (const t of map.texts(a.id)) (m[t] = m[t] ?? []).push(a)
        return m
    }
    // The ids of the actions that `text` would be bound to beside `id` where
    // both work, so that a press would do neither. Keys two actions have by
    // default are shared on purpose, each taking it where the other does not, and do not count.
    function conflicts(id, text) {
        const mine = map.defaultTexts(id).includes(text)
        return map.sharing(id, text).filter(a => !(mine && Office.KeyText.texts(a.keys).includes(text))).map(a => a.id)
    }
    // Each of `id`'s keys, or of `texts`, that conflicts, as `{ key, ids }`:
    // left by a configuration from before conflicts were refused.
    function conflictsOf(id, texts) {
        let out = []
        for (const t of texts ?? map.texts(id)) {
            const ids = map.conflicts(id, t)
            if (ids.length) out.push({ key: t, ids: ids })
        }
        return out
    }

    // The sequences to bind for `id`.
    function keys(id) { return map.chosen(id) ?? map.byId[id]?.keys ?? [] }
    // Every binding of `id` as this system spells it.
    function texts(id) { return Office.KeyText.texts(map.keys(id)) }
    function defaultTexts(id) { return Office.KeyText.texts(map.byId[id]?.keys ?? []) }
    // The binding a tooltip names.
    function hint(id) { return map.texts(id)[0] ?? "" }
    // A tooltip's `text` with the key that does it, or alone for an action left with none.
    function tip(text, id) {
        const key = map.hint(id)
        return key === "" ? text : i18nc("@info:tooltip %1 an action, %2 its key", "%1 (%2)", text, key)
    }
    // Whether a search for `query`, in lower case, finds `id`: a part of its
    // name, or one of its keys whole ("ctrl+o", not "ctrl"). Settings ›
    // Shortcuts narrows its list by it, and the Settings window finds the page.
    function found(id, query) {
        // Asked of a list that is being made again, as the kind of document changes, it may not be there.
        return !!map.byId[id] && map.byId[id].name.toLowerCase().includes(query) || map.texts(id).some(t => t.toLowerCase() === query)
    }
    // Whether a key event is one of `id`'s bindings, for a Keys handler.
    function matches(event, id) { return Office.KeyText.matches(event.key, event.modifiers, map.keys(id)) }
    // Runs what a Keys handler found its key does, if anything, and keeps the key from going further.
    function run(event, action) {
        if (!action) return
        action()
        event.accepted = true
    }
}
