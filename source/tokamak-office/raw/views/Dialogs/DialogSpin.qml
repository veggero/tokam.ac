// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import Office as Office

// A number with its unit, as LibreOffice writes it. The box itself has no number: its arrows ask for the next.
SpinBox {
    id: root

    required property Office.DialogControl control
    readonly property var values: root.control.values

    from: root.values.min !== undefined && root.values.value <= root.values.min ? 0 : -1
    to: root.values.max !== undefined && root.values.value >= root.values.max ? 0 : 1
    value: 0
    // The box would read the words in it as its number, and take that for a press of an arrow.
    valueFromText: () => 0
    // As wide as its longest number.
    implicitWidth: Math.max(Kirigami.Units.gridUnit * 6, Math.ceil(written.advanceWidth) + Kirigami.Units.gridUnit * 2.6)
    TextMetrics { id: written; font: root.font; text: root.control.text }
    Accessible.name: root.control.label
    Accessible.description: root.control.tip
    // A wheel over it scrolls the page rather than change the number, until it is being edited.
    wheelEnabled: root.activeFocus
    onValueModified: {
        const by = root.value
        root.value = 0
        if (by !== 0) root.control.step(by)
    }

    contentItem: T.TextField {
        id: field
        focus: true
        font: root.font
        color: Kirigami.Theme.textColor
        selectionColor: Kirigami.Theme.highlightColor
        selectedTextColor: Kirigami.Theme.highlightedTextColor
        selectByMouse: true
        hoverEnabled: false
        verticalAlignment: Qt.AlignVCenter
        text: root.control.text
        Accessible.name: root.control.label
        Accessible.description: root.control.tip
        onTextEdited: root.control.write(field.text)
        onEditingFinished: root.control.finish()
        onActiveFocusChanged: if (field.activeFocus) { root.control.focused(); if (field.focusReason === Qt.TabFocusReason || field.focusReason === Qt.BacktabFocusReason) field.selectAll() }
        Keys.onUpPressed: root.control.step(1)
        Keys.onDownPressed: root.control.step(-1)
        Keys.onPressed: (event) => {
            if (!(event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
                root.control.step(event.key === Qt.Key_PageUp ? 10 : -10)
                event.accepted = true
            }
        }
    }
}
