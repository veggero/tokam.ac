// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// A name typed over where it is shown - a node's, a lane's, a marker's, a
// frame's: open() puts it there with the name selected; Return, or going
// elsewhere, keeps what is typed, Escape the name as it was. Escape is the
// field's while it is open, not a shortcut of the list or panel around it.
TextField {
    id: field

    // Where the keyboard goes back to after Return or Escape; a click
    // elsewhere keeps it where it went.
    property Item keysBack: null
    // The name it opened on: typed back, or with spaces around, it is no rename.
    property string was: ""
    // Open, whether or not what holds it is on show.
    property bool editing: false

    signal renamed(string name)
    // After renamed(), either way: what makes the field only while renaming lets it go here.
    signal closed()

    objectName: "renameField"
    visible: field.editing
    // Hidden, it gives up the keyboard rather than swallowing keys unseen.
    focus: field.editing

    function open(name) {
        field.was = name
        field.text = name
        field.editing = true
        field.forceActiveFocus()
        field.selectAll()
    }

    function close(keep) {
        if (!field.editing) return
        field.editing = false
        if (keep && field.text.trim() !== field.was) field.renamed(field.text)
        field.closed()
    }

    function answer(keep) {
        field.close(keep)
        if (field.keysBack) field.keysBack.forceActiveFocus()
    }

    onActiveFocusChanged: if (!activeFocus) field.close(true)
    // Return ends the rename here, rather than going on to open or toggle what holds the name.
    Keys.onReturnPressed: field.answer(true)
    Keys.onEnterPressed: field.answer(true)
    Keys.onEscapePressed: field.answer(false)
    Keys.onShortcutOverride: (event) => event.accepted = event.key === Qt.Key_Escape
}
