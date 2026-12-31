// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// How compact a row of controls has to be to fit its width: `level` 0 is the
// row as designed, each step up gives something away (labels become icons, a
// slider goes), up to `levels`. It steps up while what the row needs at its
// current level is more than it has, and back down once what the step saved,
// measured as it was taken, would fit again.
QtObject {
    id: fit

    // What the row needs across at the current level: its implicit width.
    property real needed: 0
    property real available: 0
    property int levels: 1
    readonly property alias level: fit.current

    property int current: 0
    // What stepping up to each level saved; what was needed before the last step, until it is measured.
    property var saved: []
    property real before: -1

    function update() {
        // Not laid out yet.
        if (fit.available <= 0) return
        // The first word after a step says what it saved.
        if (fit.before >= 0) {
            fit.saved[fit.current] = Math.max(0, fit.before - fit.needed)
            fit.before = -1
        }
        if (fit.needed > fit.available && fit.current < fit.levels) {
            fit.before = fit.needed
            ++fit.current
        } else if (fit.current > 0 && fit.needed + (fit.saved[fit.current] ?? 0) <= fit.available) {
            --fit.current
        }
    }
    // Once a turn, after the layout has settled; it goes with the fit, so never runs after it.
    readonly property Timer settle: Timer {
        interval: 0
        onTriggered: fit.update()
    }
    onNeededChanged: fit.settle.restart()
    onAvailableChanged: fit.settle.restart()
    Component.onCompleted: fit.settle.restart()
}
