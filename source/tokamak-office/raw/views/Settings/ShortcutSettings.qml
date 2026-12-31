// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Every key there is: the application's own, read from Keymap, the list the
// shortcuts themselves are bound from, and those of LibreOffice's commands.
SettingsPage {
    id: shortcuts

    // The action whose row last listened for a key or asked about one: the
    // others give theirs up, so a question never sits under one row while
    // another listens.
    property string busyId: ""
    // Whose keys are listed: 0 the application's, then those of each kind of document.
    property int whose: 0
    readonly property var map: shortcuts.whose === 0 ? Office.Keymap : commandKeys
    CommandKeys {
        id: commandKeys
        kind: Math.max(0, shortcuts.whose - 1)
        // Typing the name of a command without a key finds it too.
        others: shortcuts.query.length < 2 ? [] : Office.CommandCatalog.all(commandKeys.kind)
            .filter(c => c.name.toLowerCase().includes(shortcuts.query)).slice(0, 50).map(c => c.id)
    }

    // Each row reads its own keys, so a change remakes none: every row made again takes seconds.
    readonly property var sections: shortcuts.map.contexts.filter(c => c.title !== "").map(c => ({
        title: c.title, note: c.note,
        actions: c.actions.map(a => ({ id: a.id, name: a.name, held: !!a.held, range: !!a.range }))
    }))
    readonly property var shown: {
        // The shortcuts whose name, keys or place contain the search.
        const q = shortcuts.query
        if (q === "") return shortcuts.sections
        return shortcuts.sections.map(s => ({ title: s.title, note: s.note, actions: s.actions.filter(a =>
            shortcuts.map.found(a.id, q) || s.title.toLowerCase().includes(q)) }))
            .filter(s => s.actions.length > 0)
    }

    // Searched for something these keys do not have, others that do are shown.
    onQueryChanged: Qt.callLater(shortcuts.lookElsewhere)
    function lookElsewhere() {
        const q = shortcuts.query
        if (q.length < 2 || shortcuts.shown.length > 0) return
        const named = (kind) => Office.CommandCatalog.all(kind).some(c => c.name.toLowerCase().includes(q))
        const at = [Office.Keymap.contexts.some(c => c.title !== "" && c.actions.some(a => Office.Keymap.found(a.id, q))), named(0), named(1), named(2)].indexOf(true)
        if (at >= 0) shortcuts.whose = at
    }

    changed: shortcuts.map.changedCount > 0
    resetTip: i18n("Put every shortcut back on its default keys")
    function askReset() { shortcutsResetPrompt.open() }

    Office.JoinedButtons {
        objectName: "whoseKeys"
        model: [{ text: i18n("Tokamak Office") }, { text: i18n("Text Documents") }, { text: i18n("Spreadsheets") }, { text: i18n("Presentations") }]
        currentIndex: shortcuts.whose
        onActivated: (index) => { shortcuts.busyId = ""; shortcuts.whose = index }
    }
    Office.MutedLabel {
        Layout.fillWidth: true
        text: shortcuts.whose === 0 ? i18n("Click a key to change or remove it, or + to add another.")
                                    : i18n("The keys of LibreOffice's commands. Search for one that has none to give it one.")
        wrapMode: Text.Wrap
    }

    Office.ConfirmDialog {
        id: shortcutsResetPrompt
        title: i18n("Reset all shortcuts?")
        subtitle: i18np("The shortcut you changed goes back to its default keys.",
                        "The %1 shortcuts you changed go back to their default keys.", shortcuts.map.changedCount)
        confirmText: i18n("Reset All")
        confirmIcon: "edit-undo"
        onConfirmed: shortcuts.map.resetAll()
    }

    Repeater {
        model: shortcuts.shown
        SettingsSection {
            id: section
            required property var modelData
            title: modelData.title
            note: modelData.note
            Repeater {
                model: section.modelData.actions
                ShortcutRow {
                    required property var modelData
                    map: shortcuts.map
                    entry: modelData
                }
            }
        }
    }
    Label {
        Layout.topMargin: Kirigami.Units.gridUnit * 2
        Layout.alignment: Qt.AlignHCenter
        visible: shortcuts.shown.length === 0
        text: i18n("None of these matches “%1”", shortcuts.query)
        color: Kirigami.Theme.disabledTextColor
    }
}
