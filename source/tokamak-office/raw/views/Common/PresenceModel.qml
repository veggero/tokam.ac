// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// A ListModel kept in step with a plain list of entries by their `key`, so a
// view over it lets things come and go rather than being rebuilt: a new entry
// arrives as a new row, after anything leaving from its place; one that went
// away stays as a `leaving` row until its delegate is away and calls
// `drop(uid)`, also one that never moved in: made and leaving within one
// frame, it is away as sync() marks it, and goes once sync() is done with the
// rows. One still there keeps its row and has its roles updated. Every entry
// must carry the same roles.
ListModel {
    id: model

    property int serial: 0
    // The rows found away while sync() walks them.
    property var awayInSync: null

    function sync(entries) {
        model.awayInSync = []
        // What is still wanted keeps its row, in the order it had.
        let next = 0
        for (let i = 0; i < model.count; ++i) {
            let row = model.get(i)
            if (row.leaving) continue
            let at = -1
            for (let j = next; j < entries.length; ++j) if (entries[j].key === row.key) { at = j; break }
            if (at < 0) model.setProperty(i, "leaving", true)
            else next = at + 1
        }
        // The rest goes in after whatever comes before it.
        let pos = 0
        for (const entry of entries) {
            let at = model.rowOf(entry.key)
            if (at >= 0) {
                for (const role in entry) if (model.get(at)[role] !== entry[role]) model.setProperty(at, role, entry[role])
                pos = at + 1
                continue
            }
            // After what is leaving from here, so that goes where it stood.
            while (pos < model.count && model.get(pos).leaving) pos += 1
            model.insert(pos, Object.assign({ uid: ++model.serial, leaving: false }, entry))
            pos += 1
        }
        const away = model.awayInSync
        model.awayInSync = null
        for (const uid of away) model.drop(uid)
    }

    // The row of the entry `key` that is not leaving, or -1.
    function rowOf(key) {
        for (let i = 0; i < model.count; ++i) {
            let row = model.get(i)
            if (row.key === key && !row.leaving) return i
        }
        return -1
    }

    function drop(uid) {
        if (model.awayInSync) {
            model.awayInSync.push(uid)
            return
        }
        for (let i = 0; i < model.count; ++i) if (model.get(i).uid === uid) { model.remove(i); return }
    }
}
