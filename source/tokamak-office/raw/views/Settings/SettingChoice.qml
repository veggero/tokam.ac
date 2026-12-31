// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A combo box over [{ id, text }] showing the entry whose id is `value`.
ComboBox {
    id: root

    required property var choices
    property var value
    signal chosen(var id)

    readonly property int valueIndex: Math.max(0, root.choices.findIndex(c => c.id === root.value))

    // Shows `value` again, for a choice that was not taken.
    function revert() { root.currentIndex = Qt.binding(() => root.valueIndex) }

    Layout.preferredWidth: 180
    // A wheel over it scrolls the page rather than change the choice.
    wheelEnabled: false
    model: root.choices
    textRole: "text"
    currentIndex: root.valueIndex
    onActivated: (index) => root.chosen(root.choices[index].id)
}
