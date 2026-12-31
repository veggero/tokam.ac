// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Something the application does, wherever it is asked for: in the File menu,
// with its key, or by typing its name in Find a command.
Action {
    // Its id in the Keymap, whose keys the window binds; "" for one with none.
    property string key: ""
    // Other words Find a command finds it by.
    property string keywords: ""
    // Its name where nothing around it says what it is about.
    property string fullName: action.text
    readonly property string tip: action.key ? Office.Keymap.tip(action.fullName.replace("…", ""), action.key) : action.fullName
    id: action
}
