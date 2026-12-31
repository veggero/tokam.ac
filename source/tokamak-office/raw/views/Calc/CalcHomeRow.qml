// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What the cells look like, and what is done to them most.
Office.CommandRow {
    id: row

    required property Item calc

    Office.CommandMenuButton {
        command: "Paste"
        split: true
        popup: Office.CommandMenu { commands: ["PasteUnformatted", "", "PasteOnlyValue", "PasteOnlyText", "PasteOnlyFormula", "PasteTransposed", "", "PasteSpecial"] }
    }
    Office.CommandButton { command: "Cut" }
    Office.CommandButton { command: "Copy" }
    Office.CommandSeparator {}
    Office.FontNameBox {}
    Office.FontSizeBox {}
    Office.CommandSeparator {}
    Office.CommandButton { command: "Bold" }
    Office.CommandButton { command: "Italic" }
    Office.CommandButton { command: "Underline" }
    Office.CommandSeparator {}
    Office.ColorCommandButton { command: "Color"; label: i18n("Text Color") }
    Office.ColorCommandButton { command: "BackgroundColor"; label: i18n("Cell Background"); noneText: i18nc("no color", "None"); lastColor: "#ffeb84" }
    Office.BordersMenu {}
    Office.CommandSeparator {}
    Office.CommandButton { command: "AlignLeft" }
    Office.CommandButton { command: "AlignHorizontalCenter" }
    Office.CommandButton { command: "AlignRight" }
    Office.CommandButton { command: "WrapText" }
    Office.CommandMenuButton {
        command: "ToggleMergeCells"
        split: true
        popup: Office.CommandMenu { commands: ["MergeCells", "SplitCell"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "NumberFormatCurrency" }
    Office.CommandButton { command: "NumberFormatPercent" }
    Office.CommandButton { command: "NumberFormatIncDecimals" }
    Office.CommandButton { command: "NumberFormatDecDecimals" }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "InsertRowsAfter"
        split: true
        popup: Office.CommandMenu { commands: ["InsertRowsBefore", "InsertRowsAfter", "DeleteRows", "", "RowHeight", "SetOptimalRowHeight", "HideRow", "ShowRow"] }
    }
    Office.CommandMenuButton {
        command: "InsertColumnsAfter"
        split: true
        popup: Office.CommandMenu { commands: ["InsertColumnsBefore", "InsertColumnsAfter", "DeleteColumns", "", "ColumnWidth", "SetOptimalColumnWidth", "HideColumn", "ShowColumn"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "DataFilterAutoFilter"; labelled: true; label: i18nc("@action:button", "Filter"); on: row.calc.modes.filter ?? false }
    Office.SumButton {}
    Office.CommandSeparator {}
    Office.CommandMenuButton { command: "ConditionalFormatMenu"; label: i18n("Conditional Formatting"); tip: label; popup: Office.ConditionGallery { calc: row.calc } }
    Office.CommandButton { command: "FormatPaintbrush" }
    Office.CommandMenuButton {
        command: "Delete"
        arguments: ({ Flags: "SVDF" })
        split: true
        iconName: "edit-clear"
        label: i18nc("@action:button what is in the selected cells", "Clear Contents")
        tip: label
        popup: Office.CommandMenu {
            commands: [
                { command: "Delete", arguments: { Flags: "SVDF" }, label: i18nc("@action:inmenu clear", "Contents") }, { command: "ResetAttributes", label: i18nc("@action:inmenu clear", "Formatting") },
                { command: "Delete", arguments: { Flags: "N" }, label: i18nc("@action:inmenu clear", "Comments") }, { command: "Delete", arguments: { Flags: "A" }, label: i18nc("@action:inmenu clear", "Everything") }, "",
                { command: "Delete", label: i18nc("@action:inmenu clear", "Choose…") }
            ]
        }
    }
    Office.CommandMenuButton {
        command: "InsertCell"
        split: true
        iconName: "edit-table-cell-split"
        popup: Office.CommandMenu { commands: ["InsertCell", "DeleteCell", "", "FormatCellDialog"] }
    }
    Office.CommandButton { command: "SearchDialog"; labelled: true; label: i18n("Find and Replace"); tip: Office.Keymap.tip(i18n("Find and Replace"), "edit.replace"); run: () => Office.Editing.editor.replace() }
}
