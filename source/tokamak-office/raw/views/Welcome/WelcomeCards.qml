// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Cards in rows as wide as the page, the arrows going from one to the next.
//   delegate: a WelcomeCard, with `modelData` and `index`
GridLayout {
    id: grid

    property alias model: cards.model
    property alias delegate: cards.delegate
    readonly property alias count: cards.count
    // The cards' widths may be a pixel apart, their pictures all have the same height.
    readonly property int pictureHeight: Math.round(((width + columnSpacing) / columns - columnSpacing) * 0.72)
    // Up from the first row, down from the last: false when there is nothing there.
    property var above: () => false
    property var below: () => false

    function focusFirst(reason) { cards.itemAt(0)?.forceActiveFocus(reason ?? Qt.TabFocusReason) }

    columnSpacing: Kirigami.Units.largeSpacing * 1.5
    rowSpacing: Kirigami.Units.largeSpacing * 1.5
    columns: Math.max(1, Math.floor((width + columnSpacing) / (Kirigami.Units.gridUnit * 9 + columnSpacing)))
    uniformCellWidths: true

    function step(event) {
        const at = Array.from({ length: cards.count }, (_, i) => cards.itemAt(i)).findIndex(c => c?.activeFocus)
        const by = { [Qt.Key_Right]: 1, [Qt.Key_Left]: -1, [Qt.Key_Down]: grid.columns, [Qt.Key_Up]: -grid.columns }[event.key]
        if (at < 0 || !by) return
        event.accepted = true
        const card = cards.itemAt(at), last = at + by >= cards.count && by > 1 && Math.floor(at / grid.columns) < Math.floor((cards.count - 1) / grid.columns)
        if (!card.ringed) return card.ring()
        const next = cards.itemAt(last ? cards.count - 1 : at + by)
        if (next) next.forceActiveFocus(by < 0 ? Qt.BacktabFocusReason : Qt.TabFocusReason)
        else if (by < 0) grid.above()
        else if (by > 1) grid.below()
    }
    Keys.onPressed: (event) => grid.step(event)

    Repeater { id: cards }
    // A last row that is not full leaves its places empty rather than spread out.
    Repeater {
        model: Math.max(0, grid.columns - cards.count)
        Item { Layout.fillWidth: true }
    }
}
