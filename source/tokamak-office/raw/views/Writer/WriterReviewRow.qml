// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Reading it again, and with others.
Office.CommandRow {
    id: row

    required property Item writer

    Office.CommandButton { command: "SpellingAndGrammarDialog"; labelled: true; label: i18n("Spelling") }
    Office.CommandButton { command: "SpellOnline"; label: i18n("Check Spelling While Typing") }
    Office.CommandButton { command: "ThesaurusDialog"; labelled: true; label: i18n("Thesaurus") }
    Office.CommandMenuButton {
        command: "LanguageMenu"
        labelled: true
        label: i18n("Language")
        tip: i18n("The language of the paragraph, or of what is selected")
        popup: Menu {
            Repeater {
                // The paragraph's too, where there is no dictionary for it.
                model: ["", "zxx", ...row.writer.languages].includes(row.writer.language) ? row.writer.languages : [...row.writer.languages, row.writer.language]
                Office.CheckEntry {
                    required property string modelData
                    text: Office.Languages.name(modelData)
                    on: row.writer.language === modelData
                    onTriggered: row.writer.setParagraph({ CharLocale: modelData }, i18n("Language"))
                }
            }
            MenuSeparator {}
            Office.CheckEntry { text: i18nc("@option:radio no language: a text whose spelling is not checked", "None (Do Not Check Spelling)"); on: row.writer.language === "zxx"; onTriggered: row.writer.setParagraph({ CharLocale: "zxx" }, i18n("Language")) }
        }
    }
    Office.CommandButton { command: "WordCountDialog"; labelled: true; label: i18n("Word Count") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertAnnotation"; labelled: true; label: i18n("Comment") }
    Office.CommandButton { command: "PreviousComment"; icon.name: "go-up"; label: i18n("Previous Comment"); enabled: row.writer.comments > 0 }
    Office.CommandButton { command: "NextComment"; icon.name: "go-down"; label: i18n("Next Comment"); enabled: row.writer.comments > 0 }
    Office.CommandSeparator {}
    Office.CommandButton { command: "TrackChanges"; labelled: true; label: i18n("Record Changes") }
    Office.CommandButton { command: "ShowTrackedChanges"; labelled: true; label: i18n("Show Changes") }
    Office.CommandButton { command: "PreviousTrackedChange" }
    Office.CommandButton { command: "NextTrackedChange" }
    Office.CommandMenuButton {
        command: "AcceptTrackedChange"
        split: true
        labelled: true
        label: i18nc("@action:button a recorded change", "Accept")
        choosable: row.writer.changes > 0
        popup: Office.CommandMenu { commands: ["AcceptTrackedChange", "AcceptTrackedChangeToNext", "AcceptAllTrackedChanges"] }
    }
    Office.CommandMenuButton {
        command: "RejectTrackedChange"
        split: true
        labelled: true
        label: i18nc("@action:button a recorded change", "Reject")
        choosable: row.writer.changes > 0
        popup: Office.CommandMenu { commands: ["RejectTrackedChange", "RejectTrackedChangeToNext", "RejectAllTrackedChanges"] }
    }
    Office.CommandButton { command: "AcceptTrackedChanges"; labelled: true; label: i18n("Manage Changes") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "CompareDocuments"; labelled: true; label: i18nc("@action:button with another document", "Compare") }
    Office.CommandButton { command: "MergeDocuments"; icon.name: "merge"; labelled: true; label: i18nc("@action:button the changes of another copy of this document", "Merge") }
}
