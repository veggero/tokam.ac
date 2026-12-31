// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// How the sheet is shown, which changes nothing of it.
Office.CommandRow {
    id: row

    required property Item calc
    readonly property var modes: row.calc.modes

    component Option: Office.ToggleButton {
        property string mode
        property list<string> options
        property var values: [false, true]
        on: row.modes[mode] ?? false
        onClicked: {
            const wanted = {}
            for (const option of options) wanted[option] = values[on ? 0 : 1]
            row.calc.setView(wanted)
        }
    }

    Office.ToggleButton { text: i18nc("@option:radio view of a sheet", "Normal"); icon.name: "table"; display: AbstractButton.TextBesideIcon; on: !row.calc.paged; onClicked: row.calc.paged = false }
    Office.ToggleButton { text: i18nc("@option:radio view of a sheet", "Page Breaks"); icon.name: "view-pages-single"; display: AbstractButton.TextBesideIcon; on: row.calc.paged; onClicked: row.calc.paged = true }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "FreezePanes"
        split: true
        labelled: true
        label: i18nc("@action:button keep rows and columns in sight", "Freeze")
        popup: Menu {
            id: freezing
            readonly property var view: row.calc.view
            readonly property int columns: view?.sheet?.frozenColumns ?? 0
            readonly property int rows: view?.sheet?.frozenRows ?? 0
            component Kept: Office.CheckEntry {
                required property int columns
                required property int rows
                on: enabled && freezing.columns === columns && freezing.rows === rows
                onTriggered: row.calc.freeze(columns, rows)
            }
            Kept { text: i18nc("@option:radio freeze", "Above and Before the Cursor"); columns: freezing.view?.cursorCells.x ?? 0; rows: freezing.view?.cursorCells.y ?? 0; enabled: columns + rows > 0 }
            Kept { text: i18nc("@option:radio freeze", "First Row"); columns: 0; rows: 1 }
            Kept { text: i18nc("@option:radio freeze", "First Column"); columns: 1; rows: 0 }
            Kept { text: i18nc("@option:radio freeze nothing", "Nothing"); columns: 0; rows: 0 }
        }
    }
    Office.CommandSeparator {}
    Office.ToggleButton { text: i18nc("@option:check show", "Grid Lines"); icon.name: "show-grid"; display: AbstractButton.TextBesideIcon; on: row.modes.grid ?? true; onClicked: { Office.Editing.document.run("ToggleSheetGrid"); row.calc.refresh() } }
    Option { mode: "headers"; options: ["HasColumnRowHeaders"]; text: i18nc("@option:check show", "Column and Row Headers"); icon.name: "edit-table-insert-row-above" }
    Office.ToggleButton { text: i18nc("@option:check show", "Formula Bar"); icon.name: "code-function"; on: row.calc.barShown; onClicked: row.calc.barShown = !row.calc.barShown }
    Option { mode: "outline"; options: ["IsOutlineSymbolsSet"]; text: i18nc("@option:check show", "Group Buttons"); icon.name: "object-group" }
    Option { mode: "zeros"; options: ["ShowZeroValues"]; text: i18nc("@option:check show", "Zeros"); icon.name: "draw-number" }
    Option { mode: "formulas"; options: ["ShowFormulas"]; text: i18nc("@option:check show instead of results", "Formulas"); icon.name: "insert-math-expression" }
    Option { mode: "kinds"; options: ["IsValueHighlightingEnabled"]; text: i18nc("@option:check numbers, text and formulas in different colors", "Colors by Kind of Value"); icon.name: "color-profile" }
    Option { mode: "objects"; options: ["ShowObjects", "ShowCharts", "ShowDrawing"]; values: [1, 0]; text: i18nc("@option:check show", "Pictures and Objects"); icon.name: "folder-images" }
    Office.CommandSeparator {}
    Office.ToggleButton { text: i18nc("@action:button zoom", "Selected Cells"); icon.name: "zoom-fit-selection"; display: AbstractButton.TextBesideIcon; onClicked: row.calc.fit(true) }
    Office.ToggleButton { text: i18nc("@action:button zoom", "Everything"); icon.name: "zoom-fit-best"; display: AbstractButton.TextBesideIcon; onClicked: row.calc.fit(false) }
}
