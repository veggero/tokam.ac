// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Reading it again, and with others.
Office.CommandRow {
    id: row

    required property Item calc

    Office.CommandButton { command: "SpellDialog"; labelled: true; label: i18n("Spelling") }
    Office.CommandButton { command: "SpellOnline"; label: i18n("Check Spelling While Typing") }
    Office.CommandButton { command: "ThesaurusDialog"; labelled: true; label: i18n("Thesaurus") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertAnnotation"; labelled: true; label: i18n("Comment"); enabled: true }
    Office.CommandButton { command: "PreviousComment"; icon.name: "go-up"; label: i18n("Previous Comment"); enabled: row.calc.comments.length > 0 }
    Office.CommandButton { command: "NextComment"; icon.name: "go-down"; label: i18n("Next Comment"); enabled: row.calc.comments.length > 0 }
    Office.CommandMenuButton {
        command: "DeleteNote"
        iconName: "edit-delete"
        label: i18nc("@action:button", "Delete Comments")
        tip: label
        popup: Office.CommandMenu { commands: [{ command: "Delete", arguments: { Flags: "N" }, label: i18nc("@action:inmenu", "Comments of Selected Cells") }, { command: "DeleteAllNotes", label: i18nc("@action:inmenu", "Every Comment of the Sheet") }] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "Protect"; labelled: true; label: i18n("Protect Sheet"); on: row.calc.modes.protected ?? false }
    Office.CommandButton { command: "ToolProtectionDocument"; icon.name: "object-locked"; labelled: true; label: i18n("Protect Workbook"); on: row.calc.modes.locked ?? false }
    Office.CommandButton { command: "CellProtection"; icon.name: "lock"; labelled: true; label: i18nc("@option:check cells that do not change once the sheet is protected", "Lock Cells"); tip: i18n("Whether these cells are protected with the sheet"); on: row.calc.modes.locks ?? false }
    Office.CommandSeparator {}
    Office.CommandButton { command: "TraceChangeMode"; icon.name: "document-edit"; labelled: true; label: i18n("Record Changes") }
    Office.CommandButton { command: "ShowChanges"; icon.name: "view-visible"; labelled: true; label: i18n("Show Changes…") }
    Office.CommandButton { command: "AcceptChanges"; icon.name: "dialog-ok-apply"; labelled: true; label: i18n("Manage Changes…") }
    Office.CommandMenuButton {
        command: "CommentChange"
        iconName: "overflow-menu"
        label: i18nc("@action:button recorded changes", "More About Changes")
        tip: label
        popup: Office.CommandMenu { commands: ["CommentChange", "ProtectTraceChangeMode"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "CompareDocuments"; labelled: true; label: i18nc("@action:button with another document", "Compare"); run: () => other.ask("CompareDocuments", i18nc("@title:window", "Compare With")) }
    Office.CommandButton { command: "MergeDocuments"; icon.name: "merge"; labelled: true; label: i18nc("@action:button the changes of another copy of this document", "Merge"); run: () => other.ask("MergeDocuments", i18nc("@title:window", "Merge Changes From")) }

    Office.FileChooser {
        id: other
        property string command
        function ask(command, title) { other.command = command; other.title = title; other.open() }
        nameFilters: [i18n("Spreadsheets (%1)", "*.ods *.fods *.xlsx *.xls"), i18n("All files (%1)", "*")]
        onPicked: (files) => Office.Editing.document.run(other.command, { URL: String(files[0]) })
    }
}
