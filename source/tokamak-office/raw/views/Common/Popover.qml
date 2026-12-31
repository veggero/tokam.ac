// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// A popover that stays open while you work beside it (try easings, tick
// snapping targets), with a card's look: it grows in from its
// transformOrigin. Its content goes in as its one child, filling it.
//
// It closes on Escape itself rather than through Popup.CloseOnEscape: Qt
// Quick blocks every window shortcut while a popup with that policy is
// open, so Undo or Save pressed while trying a curve did nothing. While it
// has the keys, the window's keys that work everywhere (Undo, Save) still
// do; the rest are its owner's, through keyAction, or nothing: Delete must
// not reach the window and take the selected element away.
Popup {
    id: popover

    default property alias content: scope.data
    // What a key does for its owner while it has the keys, or null: the
    // Keyframes panel's own keyAction, for the Easing popover.
    property var keyAction: null

    function actionFor(event) { return popover.keyAction ? popover.keyAction(event) : null }
    // A key bound to one of the window's actions that work everywhere, but Escape, which is this popover's.
    function windowKey(event) {
        return Office.Keymap.contexts.find(c => c.id === "window").actions
            .some(a => a.id !== "unwind" && Office.Keymap.matches(event, a.id))
    }

    // The style says each side by itself, over what `padding` asks for.
    topPadding: popover.padding
    leftPadding: popover.padding
    rightPadding: popover.padding
    bottomPadding: popover.padding

    focus: true
    closePolicy: Popup.CloseOnPressOutsideParent

    contentItem: FocusScope {
        id: scope
        focus: true
        implicitWidth: children.length ? children[0].implicitWidth : 0
        implicitHeight: children.length ? children[0].implicitHeight : 0
        // Taken as a key, not left to the window's shortcuts, unless it is one that works everywhere.
        Keys.onShortcutOverride: (event) => event.accepted = !!popover.actionFor(event) || !popover.windowKey(event)
        Keys.onPressed: (event) => {
            const action = popover.actionFor(event)
            event.accepted = !!action || (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier)
            if (action) action()
            else if (event.accepted) popover.close()
        }
    }
}
