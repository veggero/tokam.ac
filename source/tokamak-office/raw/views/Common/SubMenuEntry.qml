// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// The entry `menu` made for its `subMenu`, shown only while `shown`: a
// submenu has no `visible` of its own. Hidden, the entry takes no room and
// no focus, as a MenuEntry, for a HidingMenu's arrow keys to pass over it.
QtObject {
    id: root

    required property Menu menu
    required property Menu subMenu
    property bool shown: true

    property MenuItem entry: null
    Component.onCompleted: {
        for (let i = 0; i < root.menu.count && !root.entry; ++i)
            if (root.menu.itemAt(i)?.subMenu === root.subMenu) root.entry = root.menu.itemAt(i)
    }
    readonly property Binding visibleWhile: Binding {
        when: !!root.entry
        target: root.entry
        property: "visible"
        value: root.shown
    }
    readonly property Binding heightWhile: Binding {
        when: !!root.entry
        target: root.entry
        property: "height"
        value: root.shown ? root.entry?.implicitHeight ?? 0 : 0
    }
    // Hidden, out of the arrow keys' way too: a menu's keys pass over only entries that take no focus.
    readonly property Binding focusWhile: Binding {
        when: !!root.entry
        target: root.entry
        property: "activeFocusOnTab"
        value: root.shown
    }
}
