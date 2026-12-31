// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// The wheel of a panel with scrolling lists inside it, gliding as Kirigami's
// does. A run of wheel events over the panel scrolls it on where a list slides
// under the pointer; once the run is over, the wheel over a list is the list's.
// Kirigami's handler means to do the same, but a run of a single notch never
// ends for it (its run only times out once a second event has restarted the
// timer), so after one notch on the panel every later wheel over a list
// scrolled the panel instead, at the list's ends and in its middle alike.
Kirigami.WheelHandler {
    id: handler

    filterMouseEvents: true

    // About as long as Kirigami's own run, between one event and the next.
    readonly property int runGap: 400
    property double lastScroll: 0

    // The list inside the panel at (x, y), in the panel's own pixels, that the wheel can scroll.
    function innerScrollerAt(x, y) {
        const panel = handler.target
        if (!panel || !panel.contentItem) return null
        let item = panel.contentItem
        let p = item.mapFromItem(panel, x, y)
        for (;;) {
            const child = item.childAt(p.x, p.y)
            if (!child) return null
            p = child.mapFromItem(item, p.x, p.y)
            item = child
            if (item instanceof Flickable && item.interactive && item.visible) return item
        }
    }

    onWheel: (event) => {
        const now = Date.now()
        if (now - handler.lastScroll >= handler.runGap && handler.innerScrollerAt(event.x, event.y)) {
            // Neither scrolled nor kept by the panel, which ends its run: the event goes on to the
            // list. (Accepted here, Kirigami would keep it, and the run, for itself.)
            handler.scrollFlickableTarget = false
            handler.blockTargetWheel = false
            Qt.callLater(handler.resume)
            return
        }
        handler.lastScroll = now
    }
    function resume() {
        handler.scrollFlickableTarget = true
        handler.blockTargetWheel = true
    }
}
