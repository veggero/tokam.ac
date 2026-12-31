// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// A menu made the first time it is asked for, not with the view it belongs
// to: a document's menus hold some three hundred entries, and making them all
// as it opened was two fifths of the time a document took to open, for menus
// most documents never show. `sourceComponent` is the menu; load() makes it,
// `item` is it once made.
Loader {
    active: false
    // Whether the menu is open.
    readonly property bool shown: !!item && item.visible
    // The menu, made now if it was not yet.
    function load() {
        active = true
        return item
    }
    // Shown above what it belongs to, however tall it turns out to be.
    function above(owner) {
        load().parent = owner
        item.x = 0
        item.y = Qt.binding(() => -item.height)
        item.open()
    }
}
