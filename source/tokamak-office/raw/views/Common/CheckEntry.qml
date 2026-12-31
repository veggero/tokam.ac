// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// A menu entry ticked while `on`, a state kept elsewhere (the document's, a
// list's order). A click asks for the change in onTriggered, which reads the
// state asked for as `!on`, and the tick follows `on` once it is made: a menu
// reads the state as it opens, so after an undo back to what it read then,
// a plain checkable entry kept the tick clicked (the clip menu's Speed showed
// the 2× clicked beside Normal).
MenuEntry {
    id: entry

    property bool on: false

    checkable: true
    Office.TickFollows { button: entry; on: entry.on }
}
