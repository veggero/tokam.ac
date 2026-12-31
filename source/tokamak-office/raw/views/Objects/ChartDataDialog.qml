// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The numbers of the chart selected, with the names of their rows and columns. What is changed is so at once.
Kirigami.Dialog {
    id: dialog

    required property Office.OfficeDocument document
    readonly property var now: asked.value ?? ({ columns: [], rows: [], values: [] })
    readonly property Office.OfficeQuery query: Office.OfficeQuery { id: asked; document: dialog.document; script: "charts.data"; active: dialog.visible }

    parent: Overlay.overlay
    title: i18nc("@title:window", "Chart Data")
    preferredWidth: Kirigami.Units.gridUnit * 40
    padding: Kirigami.Units.largeSpacing
    standardButtons: Kirigami.Dialog.Close
    onOpened: Qt.callLater(() => dialog.go(0, 0))
    onAboutToHide: dialog.settle()

    // The cell written last: names are at -1.
    property int row: 0
    property int column: 0
    function cell(row, column) { return list.itemAtIndex(row + 1)?.cell(column) }
    function go(row, column) {
        if (row < -1 || row >= dialog.now.rows.length || column < -1 || column >= dialog.now.columns.length || row < 0 && column < 0) return
        list.positionViewAtIndex(row + 1, ListView.Contain)
        dialog.cell(row, column)?.forceActiveFocus(Qt.TabFocusReason)
    }
    function settle() { dialog.cell(dialog.row, dialog.column)?.send() }
    function change(how, title) {
        dialog.settle()
        const next = JSON.parse(JSON.stringify(dialog.now))
        how(next)
        asked.expect(next)
        dialog.document.call("charts.set", { values: { Data: next }, title: title ?? i18nc("@action:undo", "Chart Data") }, () => asked.refresh())
    }
    function put(to, row, column, text) {
        if (row < 0) to.columns[column] = text
        else if (column < 0) to.rows[row] = text
        else to.values[row][column] = dialog.numberOf(text)
    }
    function numberOf(text) {
        if (text.trim() === "") return null
        let number = NaN
        try { number = Number.fromLocaleString(Qt.locale(), text.trim()) } catch (e) { number = Number(text) }
        return isNaN(number) ? null : number
    }
    function addRow() {
        dialog.change(to => {
            to.rows.splice(dialog.row + 1, 0, i18nc("a row of the numbers of a chart", "Row %1", to.rows.length + 1))
            to.values.splice(dialog.row + 1, 0, to.columns.map(() => null))
        }, i18n("Add Row"))
        Qt.callLater(() => dialog.go(dialog.row + 1, Math.max(0, dialog.column)))
    }
    function addColumn() {
        dialog.change(to => {
            to.columns.splice(dialog.column + 1, 0, i18nc("a column of the numbers of a chart", "Column %1", to.columns.length + 1))
            to.values.forEach(row => row.splice(dialog.column + 1, 0, null))
        }, i18n("Add Column"))
        Qt.callLater(() => dialog.go(dialog.row, dialog.column + 1))
    }
    function removeRow() {
        const at = Math.max(0, dialog.row)
        dialog.change(to => { to.rows.splice(at, 1); to.values.splice(at, 1) }, i18n("Delete Row"))
        Qt.callLater(() => dialog.go(Math.min(at, dialog.now.rows.length - 1), dialog.column))
    }
    function removeColumn() {
        const at = Math.max(0, dialog.column)
        dialog.change(to => { to.columns.splice(at, 1); to.values.forEach(row => row.splice(at, 1)) }, i18n("Delete Column"))
        Qt.callLater(() => dialog.go(dialog.row, Math.min(at, dialog.now.columns.length - 1)))
    }
    function swap() {
        dialog.change(to => {
            const { rows, columns, values } = to
            to.rows = columns
            to.columns = rows
            to.values = columns.map((_, c) => rows.map((_, r) => values[r][c]))
        }, i18n("Swap Rows and Columns"))
        Qt.callLater(() => dialog.go(0, 0))
    }
    // A table copied elsewhere goes in from the cell on, and makes the room it needs.
    function paste(row, column) {
        board.clear()
        board.paste()
        const lines = board.text.replace(/\r/g, "").replace(/\n+$/, "").split("\n").map(line => line.split("\t"))
        if (lines.length === 1 && lines[0].length === 1) return false
        dialog.change(to => {
            while (to.rows.length < row + lines.length) { to.rows.push(i18nc("a row of the numbers of a chart", "Row %1", to.rows.length + 1)); to.values.push(to.columns.map(() => null)) }
            while (to.columns.length < column + Math.max(...lines.map(line => line.length))) { to.columns.push(i18nc("a column of the numbers of a chart", "Column %1", to.columns.length + 1)); to.values.forEach(values => values.push(null)) }
            lines.forEach((line, r) => line.forEach((text, c) => { if (row + r >= 0 || column + c >= 0) dialog.put(to, row + r, column + c, text) }))
        }, i18n("Paste"))
        Qt.callLater(() => dialog.cell(row, column)?.restore())
        return true
    }
    component Cell: TextField {
        id: field
        required property int row
        required property int column
        readonly property var value: field.row < 0 ? dialog.now.columns[field.column] : field.column < 0 ? dialog.now.rows[field.row] : dialog.now.values[field.row]?.[field.column]
        readonly property string stored: typeof field.value === "number" ? field.value.toLocaleString(Qt.locale(), "f", Math.min(10, String(field.value).split(".")[1]?.length ?? 0)).replace(Qt.locale().groupSeparator, "") : field.value ?? ""
        width: Kirigami.Units.gridUnit * (field.column < 0 ? 8 : 6)
        // None where the names of both meet.
        enabled: field.row >= 0 || field.column >= 0
        opacity: enabled ? 1 : 0
        horizontalAlignment: field.row < 0 || field.column < 0 ? Text.AlignLeft : Text.AlignRight
        font.weight: field.row < 0 ? Font.DemiBold : Font.Normal
        text: field.stored
        Accessible.name: field.row < 0 ? i18nc("@label:textbox of the numbers of a chart", "Name of column %1", field.column + 1) : field.column < 0 ? i18nc("@label:textbox of the numbers of a chart", "Name of row %1", field.row + 1)
            : i18nc("@label:textbox a number of a chart: the names of its row and its column", "%1, %2", dialog.now.rows[field.row] ?? "", dialog.now.columns[field.column] ?? "")
        function restore() { field.text = field.stored }
        function send() {
            if (field.text === field.stored) return
            const text = field.text
            // Nothing else is written meanwhile.
            const next = JSON.parse(JSON.stringify(dialog.now))
            dialog.put(next, field.row, field.column, text)
            asked.expect(next)
            dialog.document.call("charts.set", { values: { Data: next }, title: i18nc("@action:undo", "Chart Data") }, () => asked.refresh())
            field.restore()
        }
        onStoredChanged: if (!field.activeFocus) field.restore()
        onActiveFocusChanged: {
            if (field.activeFocus) { dialog.row = field.row; dialog.column = field.column; field.selectAll() } else field.deselect()
        }
        onEditingFinished: field.send()
        Keys.onPressed: (event) => {
            event.accepted = true
            if (event.key === Qt.Key_Down || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { field.send(); dialog.go(field.row + 1, field.column) }
            else if (event.key === Qt.Key_Up) { field.send(); dialog.go(field.row - 1, field.column) }
            else event.accepted = event.matches(StandardKey.Paste) && dialog.paste(field.row, field.column)
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        TextEdit { id: board; visible: false }
        Flow {
            spacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true
            component Do: ToolButton { focusPolicy: Qt.TabFocus }
            Do { text: i18n("Add Row"); icon.name: "edit-table-insert-row-below"; onClicked: dialog.addRow() }
            Do { text: i18n("Add Column"); icon.name: "edit-table-insert-column-right"; onClicked: dialog.addColumn() }
            Do { text: i18n("Delete Row"); icon.name: "edit-table-delete-row"; enabled: dialog.now.rows.length > 1; onClicked: dialog.removeRow() }
            Do { text: i18n("Delete Column"); icon.name: "edit-table-delete-column"; enabled: dialog.now.columns.length > 1; onClicked: dialog.removeColumn() }
            Do { text: i18nc("@action:button the rows of numbers of a chart become its columns", "Swap Rows and Columns"); icon.name: "exchange-positions"; onClicked: dialog.swap() }
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 18
            ListView {
                id: list
                clip: true
                spacing: Kirigami.Units.smallSpacing
                contentWidth: Kirigami.Units.gridUnit * (8 + 6 * dialog.now.columns.length) + spacing * dialog.now.columns.length
                flickableDirection: Flickable.AutoFlickIfNeeded
                boundsBehavior: Flickable.StopAtBounds
                // The names of the columns first.
                model: dialog.now.rows.length + 1
                delegate: Row {
                    id: line
                    required property int index
                    spacing: Kirigami.Units.smallSpacing
                    function cell(column) { return cells.itemAt(column + 1) }
                    Repeater {
                        id: cells
                        model: dialog.now.columns.length + 1
                        Cell { required property int index; row: line.index - 1; column: index - 1 }
                    }
                }
            }
        }
    }
}
