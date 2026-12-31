// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The keys of a list of slides: SlideKeys { slides: …; view: the ListView or GridView; across: slides in a line }.
Item {
    id: root

    required property Office.Slides slides
    required property Item view
    property int across: 1
    signal menuAsked()
    signal renameAsked()
    // The document is what is wanted.
    signal entered()

    function step(by, modifiers) {
        const to = Math.max(0, Math.min(root.slides.count - 1, root.slides.current + by))
        root.slides.pick(to, modifiers & Qt.ShiftModifier)
        root.view.positionViewAtIndex(to, ListView.Contain)
    }
    // The window's own would copy what is selected on the slide: said by the view, whose keys come here only after.
    function edits(event) { return [StandardKey.Cut, StandardKey.Copy, StandardKey.Paste, StandardKey.SelectAll].some(key => event.matches(key)) }
    Keys.onPressed: (event) => {
        const slides = root.slides, alt = event.modifiers & Qt.AltModifier
        event.accepted = true
        if (event.matches(StandardKey.Cut)) return slides.cut()
        if (event.matches(StandardKey.Copy)) return slides.copy()
        if (event.matches(StandardKey.Paste)) return slides.paste()
        if (event.matches(StandardKey.SelectAll)) return slides.pickAll()
        if (event.key === Qt.Key_D && event.modifiers === Qt.ControlModifier) return slides.duplicate()
        switch (event.key) {
        case Qt.Key_Up: return alt ? slides.move(-1) : root.step(-root.across, event.modifiers)
        case Qt.Key_Down: return alt ? slides.move(1) : root.step(root.across, event.modifiers)
        case Qt.Key_Left: if (root.across > 1) return alt ? slides.move(-1) : root.step(-1, event.modifiers); break
        case Qt.Key_Right: if (root.across > 1) return alt ? slides.move(1) : root.step(1, event.modifiers); break
        case Qt.Key_PageUp: return root.step(-Math.max(1, Math.floor(root.view.height / root.view.currentItem.height)) * root.across, event.modifiers)
        case Qt.Key_PageDown: return root.step(Math.max(1, Math.floor(root.view.height / root.view.currentItem.height)) * root.across, event.modifiers)
        case Qt.Key_Home: return root.step(-slides.count, event.modifiers)
        case Qt.Key_End: return root.step(slides.count, event.modifiers)
        case Qt.Key_Delete: case Qt.Key_Backspace: return slides.remove()
        case Qt.Key_F2: return root.renameAsked()
        case Qt.Key_Menu: return root.menuAsked()
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Escape: return root.entered()
        }
        event.accepted = false
    }
}
