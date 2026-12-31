// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// Reordering the rows of a Repeater by dragging: the dragged row follows the
// pointer, the ones it passes slide aside, and on release it settles into
// its slot, where `moved(from, to)` says the list should change. Rows move
// by a RowShift.
QtObject {
    id: state

    // The Repeater of the rows, which are laid out one under another.
    required property Repeater rows
    // The space between rows.
    property real gap: 0
    property int dragIndex: -1
    property int dropIndex: -1
    // The rows a drag can reach, given when it begins; a last of -1 is the list's end.
    property int first: 0
    property int last: -1
    property real dragDy: 0
    // The list has just changed: rows take their places without sliding there.
    property bool settling: false
    signal moved(int from, int to)

    function rowHeight(i) { return state.rows.itemAt(i) ? state.rows.itemAt(i).height : 0 }
    // How far row `i` is off its place: the dragged one by the pointer, the ones it passes by its height.
    function dyOf(i) {
        if (state.dragIndex < 0) return 0
        if (i === state.dragIndex) return state.dragDy
        const h = state.rowHeight(state.dragIndex) + state.gap
        if (state.dragIndex < state.dropIndex && i > state.dragIndex && i <= state.dropIndex) return -h
        return state.dropIndex < state.dragIndex && i >= state.dropIndex && i < state.dragIndex ? h : 0
    }
    function begin(i, first = 0, last = -1) {
        state.first = first
        state.last = last
        state.dragIndex = i
        state.dropIndex = i
        state.dragDy = 0
    }
    // The row under the pointer's middle is where it would land.
    function drag(i, dy) {
        // Kept inside a list an undo may have changed since the drag began.
        const last = state.last < 0 ? state.rows.count - 1 : Math.min(state.last, state.rows.count - 1)
        const at = state.rows.itemAt(i), top = state.rows.itemAt(state.first), bottom = state.rows.itemAt(last)
        const lo = top.y - at.y, hi = bottom.y + bottom.height - at.y - at.height
        state.dragDy = Math.max(lo, Math.min(hi, dy))
        const middle = at.y + at.height / 2 + state.dragDy
        let to = i
        for (let j = state.first; j <= last; ++j) {
            const it = state.rows.itemAt(j)
            if ((j > i && middle > it.y + it.height / 2) || (j < i && middle < it.y + it.height / 2 && to === i)) to = j
        }
        // Pushed against either end, it lands there, whatever the heights.
        state.dropIndex = state.dragDy >= hi ? last : state.dragDy <= lo ? state.first : to
    }
    function settleTo(drop) {
        state.dropIndex = drop
        let off = 0
        for (let j = Math.min(drop, state.dragIndex); j < Math.max(drop, state.dragIndex); ++j)
            off += (drop > state.dragIndex ? 1 : -1) * (state.rowHeight(drop > state.dragIndex ? j + 1 : j) + state.gap)
        settle.to = off
        settle.restart()
    }
    function end() { state.settleTo(state.dropIndex) }
    function cancel() { state.settleTo(state.dragIndex) }
    // From the menu or the keyboard: the same slide a drag ends with.
    function step(i, delta) {
        const to = i + delta
        if (state.dragIndex >= 0 || to < 0 || to >= state.rows.count) return
        state.begin(i)
        state.settleTo(to)
    }

    readonly property NumberAnimation settle: NumberAnimation {
        target: state
        property: "dragDy"
        duration: Kirigami.Units.shortDuration
        easing.type: Easing.OutCubic
        onFinished: {
            state.settling = true
            if (state.dropIndex !== state.dragIndex) state.moved(state.dragIndex, state.dropIndex)
            state.dragIndex = -1
            state.dropIndex = -1
            state.dragDy = 0
            Qt.callLater(() => state.settling = false)
        }
    }
}
