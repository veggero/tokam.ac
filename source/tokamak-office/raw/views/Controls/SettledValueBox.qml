// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// A numeric field that says its number once a drag is over, for what the document answers to slowly:
// one change, one step in Undo. `stored` is what the document has; null for several that differ.
Office.DraggableValueBox {
    id: box

    property var stored: 0
    property var held: null
    signal settled(real value)

    mixed: box.stored === null && box.held === null
    value: box.held ?? box.stored ?? 0
    onValueEdited: (value) => {
        if (box.dragging) box.held = value
        else box.settled(value)
    }
    onDraggingChanged: {
        if (box.dragging || box.held === null) return
        if (box.held !== box.stored) box.settled(box.held)
        box.held = null
    }
}
