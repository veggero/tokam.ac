// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Formulas: the functions they are made of, the names of cells, what depends on what.
Office.CommandRow {
    id: row

    required property Item calc

    Office.CommandButton { command: "FunctionDialog"; labelled: true; label: i18nc("@action:button a function in a formula", "Insert Function…") }
    Office.SumButton {}
    Office.CommandSeparator {}
    Repeater {
        model: Office.FunctionIndex.usual
        Office.CommandMenuButton {
            required property var modelData
            command: "FunctionBox"
            iconName: modelData.icon
            labelled: true
            label: modelData.text
            popup: Office.FunctionPicker { category: modelData.id; calc: row.calc }
        }
    }
    Office.CommandMenuButton {
        command: "FunctionBox"
        iconName: "view-list-details"
        labelled: true
        label: i18nc("@action:button all functions", "All")
        popup: Office.FunctionPicker { calc: row.calc }
    }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "DefineName"
        labelled: true
        label: i18nc("@action:button the names of cells", "Names")
        popup: Office.CommandMenu { commands: ["AddName", "CreateNames", "InsertName", "", "DefineName", "DefineLabelRange"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "ShowPrecedents"; labelled: true; label: i18nc("@action:button arrows from the cells a formula uses", "Uses") }
    Office.CommandButton { command: "ShowDependents"; labelled: true; label: i18nc("@action:button arrows to the formulas that use a cell", "Used By") }
    Office.CommandMenuButton {
        command: "ClearArrows"
        split: true
        label: i18n("Remove Arrows")
        popup: Office.CommandMenu { commands: ["ClearArrows", "ClearArrowPrecedents", "ClearArrowDependents", "", "RefreshArrows"] }
    }
    Office.CommandMenuButton {
        command: "ShowErrors"
        iconName: "data-error"
        labelled: true
        label: i18nc("@action:button of formulas", "Errors")
        popup: Office.CommandMenu { commands: ["ShowErrors", "ShowInvalid"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "ToggleFormula"; labelled: true; label: i18n("Show Formulas"); on: row.calc.modes.formulas ?? false }
    Office.CommandMenuButton {
        command: "Calculate"
        split: true
        labelled: true
        popup: Menu {
            Office.CommandEntry { command: "Calculate" }
            Office.CommandEntry { command: "CalculateHard" }
            Office.CheckEntry { text: i18nc("@option:check formulas", "Calculate by Itself"); on: row.calc.modes.automatic ?? true; onTriggered: row.calc.calculateAlways(!on) }
            MenuSeparator {}
            Office.CommandEntry { command: "ConvertFormulaToValue" }
            Office.CommandEntry { command: "TableOperationDialog" }
        }
    }
}
