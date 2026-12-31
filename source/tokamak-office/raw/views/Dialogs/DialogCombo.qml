// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A choice of a dialog, which can be written too where LibreOffice lets it. The box holds no entries of its
// own: a list of all fonts or languages is only made when it is opened.
ComboBox {
    id: root

    required property Office.DialogControl control
    readonly property Office.DialogRows rows: root.control.rows
    readonly property real widest: Kirigami.Units.gridUnit * 24
    readonly property bool named: root.control.plainText !== "" || editable
    property string sought

    editable: root.control.type === "combobox"
    displayText: root.control.text
    editText: root.control.text
    implicitWidth: Math.max(Kirigami.Units.gridUnit * 6, Math.min(Kirigami.Units.gridUnit * 14, Math.ceil(longest.advanceWidth) + Kirigami.Units.gridUnit * 2.4))
    wheelEnabled: false
    Accessible.name: root.control.label
    Accessible.description: root.control.tip
    TextMetrics { id: longest; font: root.font; text: root.rows.widest[0] ?? "" }
    ToolTip.text: root.control.text
    ToolTip.visible: root.hovered && !root.popup.visible && !root.editable && longestShown.advanceWidth > root.width - Kirigami.Units.gridUnit * 2
    ToolTip.delay: Kirigami.Units.toolTipDelay
    TextMetrics { id: longestShown; font: root.font; text: root.control.text }

    // Written into, by a person.
    Connections {
        target: root.contentItem
        enabled: root.editable
        function onTextEdited() { root.control.write(root.contentItem.text) }
    }
    onActiveFocusChanged: if (root.activeFocus) root.control.focused(); else root.control.finish()
    Connections {
        target: root.control
        // Its text may be put back to what it was, which is no change to a binding.
        function onTextChanged() { if (root.editable) root.editText = root.control.text }
        function onSelectionWanted(start, end) { if (root.editable) root.contentItem.select(start, end) }
    }

    function pick(index) {
        if (index >= 0 && index < root.rows.count) root.control.choose(index)
    }
    Keys.onPressed: (event) => {
        const open = root.popup.visible, list = root.popup
        // The next page of the dialog.
        if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) return
        const step = { [Qt.Key_Down]: 1, [Qt.Key_Up]: -1, [Qt.Key_PageDown]: 10, [Qt.Key_PageUp]: -10 }[event.key]
        if (step && event.modifiers & Qt.AltModifier) open ? list.close() : list.open()
        else if (step) open ? list.move(step) : root.pick(Math.max(0, Math.min(root.rows.count - 1, root.rows.current + step)))
        else if (open && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) { root.pick(list.current); list.close() }
        else if (!root.editable && !open && event.key === Qt.Key_Space) list.open()
        // The box would take it even with nothing to close.
        else if (event.key === Qt.Key_Escape) open ? list.close() : root.control.window.close()
        else if (!root.editable && /[^\s\x00-\x1f\x7f]/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // The same letter again goes on to the next one with it.
            root.sought = forget.running && root.sought !== event.text ? root.sought + event.text : event.text
            forget.restart()
            const found = root.rows.find(root.sought, (open ? list.current : root.rows.current) + (root.sought.length === 1 ? 1 : 0))
            if (found >= 0) open ? list.show(found) : root.pick(found)
        } else return
        event.accepted = true
    }
    Timer { id: forget; interval: 900 }

    popup: Office.DialogList {
        rows: root.rows
        least: root.width
        y: root.height
        onAboutToShow: current = root.rows.current
        onPicked: (index) => root.pick(index)
    }
}
