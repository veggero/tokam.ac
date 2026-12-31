// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// The surface both completion lists share. A tool tip, whose window leaves the
// keyboard and the input method with the editor, as that of a Popup doesn't. The
// editor forwards the keys: arrows and pages move, Enter or Tab take, Escape closes.
ToolTip {
    id: root

    property var items: []
    property int current: 0

    signal picked(var item)

    delay: 0
    timeout: -1
    closePolicy: Popup.CloseOnPressOutside

    // Whether the key was the list's.
    function handleKey(event) {
        const count = root.items.length
        if (count === 0) return false
        switch (event.key) {
        case Qt.Key_Down: root.current = (root.current + 1) % count; return true
        case Qt.Key_Up: root.current = (root.current - 1 + count) % count; return true
        case Qt.Key_PageDown: root.current = Math.min(count - 1, root.current + 8); return true
        case Qt.Key_PageUp: root.current = Math.max(0, root.current - 8); return true
        case Qt.Key_Tab: case Qt.Key_Return: case Qt.Key_Enter: root.picked(root.items[root.current]); return true
        case Qt.Key_Escape: root.close(); return true
        }
        return false
    }
}
