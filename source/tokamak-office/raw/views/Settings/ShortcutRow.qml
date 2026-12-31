// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Office as Office
import org.kde.kirigami as Kirigami

// One action of Settings › Shortcuts: its keys as keys. A click on one
// listens for the next press to put in its place, the + after them for one
// more; Escape gives up, and while listening the key can be removed. A key
// another action already answers to where this one works is not taken
// without asking: two actions on one key would both do nothing. A changed
// action can be put back. One row of the page listens or asks at a time.
SettingsRow {
    id: row

    // { id, name, held, range }
    required property var entry
    // The KeyTable the action is in.
    property var map: Office.Keymap
    // One text per key, in its place, as this system spells them: a key is
    // changed or removed by it. Kept as one string so that a change to
    // another action's keys leaves this row's keys as they are.
    readonly property string keyText: {
        const texts = row.map.keys(row.entry.id).map(k => row.map.textOf(k))
        return (row.entry.range ? [texts[0], texts[texts.length - 1]] : texts).join("\n")
    }
    readonly property var keys: row.keyText === "" ? [] : row.keyText.split("\n")
    readonly property bool editable: !row.entry.range
    // The place among the keys a press goes to, one past the last for an
    // added key; -1 while not listening.
    property int listeningAt: -1
    readonly property bool listening: row.listeningAt >= 0
    // A key pressed that other actions already have where this one works,
    // waiting to be reassigned or let go: { slot, portable, key, ids, taken }, `taken`
    // the keys a Reassign takes off other actions, { key, ids } each.
    property var pending: null
    // The keys it shares that way already, as a configuration from before
    // conflicts were asked about can hold: { key, ids } each.
    readonly property var conflicts: row.map.custom.overrides === null ? [] : row.map.conflictsOf(row.entry.id)

    // "Open", "Open and Save", "Open, Save and Quit".
    function namesOf(ids) {
        const names = ids.map(id => row.map.byId[id].name)
        return names.length < 2 ? (names[0] ?? "")
             : i18nc("the last two of a list of actions", "%1 and %2", names.slice(0, -1).join(i18nc("between actions of a list", ", ")), names[names.length - 1])
    }
    // Every action in `taken` ({ key, ids } each), once.
    function idsOf(taken) {
        let ids = []
        for (const t of taken) for (const id of t.ids) if (!ids.includes(id)) ids.push(id)
        return ids
    }
    // The actions `taken` takes every key of.
    function leftWithout(taken) {
        return row.idsOf(taken).filter(id => row.map.texts(id).every(k => taken.some(t => t.key === k && t.ids.includes(id))))
    }
    // What a key `key` that this action and `ids` all answer to does now, and what to do about it.
    function conflictText(key, ids) {
        const all = [row.entry.id].concat(ids)
        const changeable = all.filter(id => !row.map.byId[id].range)
        return (all.length === 2 ? i18n("%1 does nothing right now: %2 both use it.", key, row.namesOf(all))
                                 : i18n("%1 does nothing right now: %2 all use it.", key, row.namesOf(all)))
            + " " + (changeable.length === all.length ? i18n("Change one of them.")
                     : i18n("Choose another key for %1.", row.namesOf(changeable)))
    }

    objectName: "shortcut:" + row.entry.id
    text: row.entry.name
    keywords: row.keys.join(" ")
    belowShown: !!row.pending || row.conflicts.length > 0
    Accessible.name: i18nc("@info:accessible shortcut row: action, keys", "%1: %2", row.entry.name,
                           row.keys.join(row.entry.range ? i18nc("a range of keys", " to ") : i18nc("alternative keys", " or ")))

    // Another row listening or asking: this one gives up its own.
    Connections {
        target: row.page
        function onBusyIdChanged() {
            if (row.page.busyId === row.entry.id) return
            row.pending = null
            if (row.listening) row.stop()
        }
    }
    function busy() { if (row.page) row.page.busyId = row.entry.id }
    // Takes the keyboard back to key `slot`, or the + when there is none.
    function focusSlot(slot) {
        let found = null
        const walk = (item) => {
            for (const kid of item.children) {
                if (kid.slot !== undefined && kid.visible && (kid.slot === slot || kid.adds && !found)) found = kid
                walk(kid)
            }
        }
        walk(row)
        if (found) found.forceActiveFocus(Qt.TabFocusReason)
    }
    // Whether the keys are being changed from the keyboard, a key reached with Tab.
    property bool keyboard: false
    // The key to take the keyboard back to once a change has made the
    // keys again, when the keys were changed from the keyboard; -1 for none.
    property int focusAfter: -1
    function changing(slot) { row.focusAfter = row.keyboard ? slot : -1 }
    onKeysChanged: {
        if (row.focusAfter < 0) return
        // After the Repeater has made the new keys.
        Qt.callLater(row.focusSlot, row.focusAfter)
        row.focusAfter = -1
    }

    function listen(slot, keyboard) {
        row.keyboard = keyboard
        row.focusAfter = -1
        row.pending = null
        row.busy()
        row.listeningAt = slot
        catcher.forceActiveFocus()
    }
    // Stops listening; the key that listened has the keyboard back.
    function stop() {
        const slot = row.listeningAt
        row.listeningAt = -1
        if (catcher.activeFocus && slot >= 0 && row.keyboard) row.focusSlot(slot)
    }
    function remove(slot, keyboard) {
        if (keyboard) row.keyboard = true
        row.changing(slot)
        row.stop()
        row.map.removeKey(row.entry.id, slot)
    }
    // A press while listening: taken at once when it is free.
    function take(portable) {
        const slot = row.listeningAt
        row.changing(slot)
        row.listeningAt = -1
        const key = row.map.textOf(portable)
        const ids = row.map.conflicts(row.entry.id, key)
        if (ids.length === 0) return row.map.setKey(row.entry.id, slot, portable, false)
        row.ask({ slot: slot, portable: portable, key: key, ids: ids, taken: [{ key: key, ids: ids }] })
    }
    // Waits on `pending` to be reassigned or let go; `fixed` when an action that has it cannot change.
    function ask(pending) {
        row.busy()
        pending.fixed = pending.ids.some(id => row.map.byId[id].range)
        row.pending = pending
        catcher.forceActiveFocus()
    }
    // Back to the default keys, asking as a key pressed does when another action has taken one since.
    function reset() {
        row.stop()
        const taken = row.map.resetConflicts(row.entry.id)
        if (taken.length === 0) { row.pending = null; return row.map.resetKeys(row.entry.id, false) }
        row.ask({ reset: true, slot: 0, key: taken.map(t => t.key).join(", "), ids: row.idsOf(taken), taken: taken })
    }
    // The pending key let go: the key it was for has the keyboard back.
    function cancel() {
        const p = row.pending
        row.pending = null
        row.focusAfter = -1
        if (p && catcher.activeFocus && row.keyboard) row.focusSlot(p.slot)
    }
    // The pending key taken off the actions that had it, and given to this one.
    function reassign() {
        const p = row.pending
        if (p) row.changing(p.slot)
        row.pending = null
        if (p && !p.fixed && p.reset) row.map.resetKeys(row.entry.id, true)
        else if (p && !p.fixed) row.map.setKey(row.entry.id, p.slot, p.portable, true)
        else if (p && catcher.activeFocus && row.keyboard) row.focusSlot(p.slot)
    }

    // A key, or the + after them, that listens for a press when clicked.
    component KeySlot: Button {
        id: slotButton
        // Its place among the keys; past the last for the + one.
        required property int slot
        property string key: ""
        readonly property bool adds: slotButton.key === ""
        readonly property bool here: row.listeningAt === slotButton.slot
        objectName: slotButton.adds ? "addKey" : "keySlot"
        text: slotButton.here ? i18n("Press a key…") : slotButton.key
        icon.name: slotButton.adds && !slotButton.here ? "list-add" : ""
        display: slotButton.adds && !slotButton.here ? AbstractButton.IconOnly : AbstractButton.TextOnly
        flat: slotButton.adds && !slotButton.here
        highlighted: slotButton.here
        // Reached with Tab too: Space or Return listens, Delete or Backspace removes the key.
        focusPolicy: Qt.StrongFocus
        onClicked: slotButton.here ? row.stop() : row.listen(slotButton.slot, slotButton.visualFocus)
        Keys.onReturnPressed: slotButton.clicked()
        Keys.onEnterPressed: slotButton.clicked()
        Keys.onDeletePressed: if (!slotButton.adds) row.remove(slotButton.slot, true)
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Backspace && !slotButton.adds) { row.remove(slotButton.slot, true); event.accepted = true }
        }
        Accessible.name: slotButton.adds ? i18n("Add a shortcut for %1", row.entry.name)
                                         : i18n("Change the shortcut %1 for %2", slotButton.key, row.entry.name)
        Accessible.description: slotButton.adds ? "" : i18n("Delete removes it")
        ToolTip.text: slotButton.here ? i18n("Press a key, or Escape to cancel")
                    : slotButton.adds ? i18n("Add another key") : i18n("Click to change or remove")
        ToolTip.visible: slotButton.hovered
        ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    RowLayout {
        spacing: Kirigami.Units.smallSpacing
        Label {
            visible: row.keys.length === 0 && !row.listening
            text: i18nc("an action with no key", "None")
            opacity: 0.7
        }
        Repeater {
            model: row.keys
            RowLayout {
                id: keyItem
                required property string modelData
                required property int index
                spacing: Kirigami.Units.smallSpacing
                Label {
                    visible: keyItem.index > 0
                    text: row.entry.range ? "–" : i18nc("between alternative keys", "or")
                    opacity: 0.7
                }
                // While a key listens, it can go instead: Delete and Backspace are keys to
                // bind. Before it, so the click that made it listen is not over it.
                Office.TipToolButton {
                    objectName: "removeKey"
                    visible: row.listeningAt === keyItem.index
                    focusPolicy: Qt.NoFocus
                    icon.name: "edit-clear"
                    display: AbstractButton.IconOnly
                    text: i18n("Remove this key")
                    onClicked: row.remove(keyItem.index)
                }
                KeySlot {
                    slot: keyItem.index
                    key: keyItem.modelData
                    enabled: row.editable
                }
            }
        }
        KeySlot {
            visible: row.editable
            slot: row.keys.length
        }
    }
    Label {
        visible: row.entry.held
        text: i18nc("a key kept pressed", "held")
        opacity: 0.7
    }
    Office.TipToolButton {
        visible: row.map.isCustom(row.entry.id)
        icon.name: "edit-undo"
        display: AbstractButton.IconOnly
        text: i18n("Use the default keys")
        objectName: "resetKeys"
        onClicked: row.reset()
    }

    // Takes the next press while listening, before any shortcut sees it; and
    // Return or Escape while a taken key waits.
    Item {
        id: catcher
        parent: row
        Keys.onShortcutOverride: (event) => event.accepted = row.listening || !!row.pending
        Keys.onPressed: (event) => {
            if (row.pending) {
                event.accepted = true
                if (event.key === Qt.Key_Escape) row.cancel()
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) row.reassign()
                return
            }
            if (!row.listening) return
            event.accepted = true
            if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) return row.stop()
            const portable = Office.KeyText.portable(event.key, event.modifiers)
            if (portable !== "") row.take(portable)
        }
        onActiveFocusChanged: if (!activeFocus) row.stop()
    }

    below: [
        // Made only when asked: one in each of the many rows costs the page its speed.
        Loader {
            Layout.fillWidth: true
            active: !!row.pending
            visible: active
            sourceComponent: Kirigami.InlineMessage {
                objectName: "keyTaken"
                visible: true
                type: Kirigami.MessageType.Warning
                // The actions a Reassign leaves with no key at all.
                readonly property var bare: !row.pending || row.pending.fixed ? [] : row.leftWithout(row.pending.taken)
                text: !row.pending ? ""
                    : row.pending.fixed ? row.map.fixedText(row.pending.key, row.namesOf(row.pending.ids))
                    : (row.pending.reset ? i18n("The default %1 is now used by %2. Take it back for %3?", row.pending.key, row.namesOf(row.pending.ids), row.entry.name)
                                         : i18n("%1 is used by %2. Use it for %3 instead?", row.pending.key, row.namesOf(row.pending.ids), row.entry.name))
                      + (bare.length === 0 ? "" : " " + i18np("%2 will have no shortcut.", "%2 will have no shortcuts.", bare.length, row.namesOf(bare)))
                actions: [
                    Kirigami.Action {
                        objectName: "reassignKey"
                        text: i18n("Reassign")
                        icon.name: "dialog-ok-apply"
                        visible: !!row.pending && !row.pending.fixed
                        onTriggered: row.reassign()
                    },
                    Kirigami.Action {
                        objectName: "cancelKey"
                        text: i18n("Cancel")
                        icon.name: "dialog-cancel"
                        onTriggered: row.cancel()
                    }
                ]
            }
        },
        Repeater {
            model: row.pending ? [] : row.conflicts
            Kirigami.InlineMessage {
                id: conflict
                required property var modelData
                objectName: "keyConflict"
                Layout.fillWidth: true
                visible: true
                type: Kirigami.MessageType.Warning
                text: row.conflictText(conflict.modelData.key, conflict.modelData.ids)
                actions: [
                    Kirigami.Action {
                        objectName: "changeKey"
                        text: i18n("Choose Another Key")
                        icon.name: "edit-entry"
                        visible: row.editable
                        onTriggered: row.listen(row.keys.indexOf(conflict.modelData.key), false)
                    }
                ]
            }
        }
    ]
}
