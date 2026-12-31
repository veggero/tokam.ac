// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Scrolls `flickable` to whatever in it takes the keyboard's focus. Tab went
// on to controls scrolled out of view, and the arrows then changed a setting
// nobody could see.
QtObject {
    id: root

    property Flickable flickable
    // Room left above and below what is revealed.
    property real margin: 20

    readonly property Item focused: root.flickable ? root.flickable.Window.activeFocusItem : null
    onFocusedChanged: {
        // A press takes the focus too: scrolled then, the release lands off what was pressed.
        if (!root.focused || root.focused.focusReason === Qt.MouseFocusReason) return
        for (let p = root.focused; p; p = p.parent)
            if (p === root.flickable.contentItem) return root.reveal(root.focused)
    }

    // Scrolls just enough for `item` to be wholly in view.
    function reveal(item) {
        const flick = root.flickable
        const top = item.mapToItem(flick.contentItem, 0, 0).y
        const bottom = top + item.height
        if (bottom > flick.contentY + flick.height) flick.contentY = Math.max(0, Math.min(bottom - flick.height + root.margin, flick.contentHeight - flick.height))
        else if (top < flick.contentY) flick.contentY = Math.max(0, top - root.margin)
    }
}
