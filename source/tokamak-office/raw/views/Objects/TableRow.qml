// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The commands of the table the caret is in.
Office.CommandRow {
    id: row
    readonly property bool inText: Office.Editing.document?.kind === Office.OfficeDocument.Text

    Office.CommandButton { command: "InsertRowsBefore" }
    Office.CommandButton { command: "InsertRowsAfter" }
    Office.CommandButton { command: "InsertColumnsBefore" }
    Office.CommandButton { command: "InsertColumnsAfter" }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "DeleteTable"
        label: i18nc("@action:button", "Delete")
        labelled: true
        popup: Office.CommandMenu { commands: [{ command: "DeleteRows", label: i18nc("@item:inmenu of a table", "Delete Rows") }, { command: "DeleteColumns", label: i18nc("@item:inmenu of a table", "Delete Columns") }, "DeleteTable"] }
    }
    Office.CommandMenuButton {
        command: "SelectTable"
        label: i18nc("@action:button", "Select")
        labelled: true
        popup: Office.CommandMenu { commands: [...(row.inText ? ["EntireCell"] : []), "EntireRow", "EntireColumn", "SelectTable"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "MergeCells"; labelled: true }
    Office.CommandButton { command: "SplitCell"; labelled: true }
    Office.CommandSeparator {}
    Office.CommandButton { command: "CellVertTop"; icon.name: "align-vertical-top" }
    Office.CommandButton { command: "CellVertCenter"; icon.name: "align-vertical-center" }
    Office.CommandButton { command: "CellVertBottom"; icon.name: "align-vertical-bottom" }
    Office.ColorCommandButton { command: row.inText ? "TableCellBackgroundColor" : "FillColor"; iconName: "fill-color"; label: i18n("Cell Background"); noneText: i18nc("no color", "None"); lastColor: "#dcf1e4" }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "SetOptimalColumnWidth"
        label: i18nc("@action:button of a table", "Size")
        labelled: true
        popup: Office.CommandMenu { commands: ["SetOptimalColumnWidth", "DistributeColumns", "SetMinimalColumnWidth", "", "SetOptimalRowHeight", "DistributeRows", "SetMinimalRowHeight"] }
    }
    Office.ArrangeButton { property bool shown: !row.inText }
    Office.AlignButton { property bool shown: !row.inText }
    Office.CommandButton { property bool shown: row.inText; command: "AutoFormat"; label: i18nc("@action:button", "Table Style…"); labelled: true }
    Office.CommandButton { property bool shown: row.inText; command: "InsertFormula"; labelled: true; label: i18nc("@action:button", "Formula") }
    Office.CommandButton { property bool shown: row.inText; command: "TableSort"; labelled: true; label: i18nc("@action:button", "Sort…") }
    Office.CommandButton { command: "TableDialog"; labelled: true; label: i18nc("@action:button", "Table Properties…") }
}
