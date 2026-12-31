// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// Where a comment is written: Enter gives it, Shift+Enter goes to a new line, Escape gives up.
TextArea {
    id: field

    signal given(string text)
    signal givenUp()
    function take() { field.forceActiveFocus(); field.cursorPosition = field.length }

    wrapMode: TextEdit.Wrap
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) field.givenUp()
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) field.given(field.text.trim())
        else return
        event.accepted = true
    }
}
