// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// One undo step on `manager` while `active`: opened as it turns on, closed as
// it turns off or as this goes away mid-gesture.
QtObject {
    id: root

    property var manager: null
    property string text
    property bool active: false

    property bool open: false
    onActiveChanged: {
        if (root.active === root.open || !root.manager) return
        root.open = root.active
        if (root.active) root.manager.journal.beginGesture(root.text)
        else root.manager.journal.endGesture()
    }
    // Takes back what the gesture did, recording nothing.
    function cancel() {
        if (!root.open) return
        root.open = false
        root.manager.journal.cancelGesture()
    }
    Component.onDestruction: if (root.open) root.manager.journal.endGesture()
}
