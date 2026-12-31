// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Reading the slides again, and with others.
Office.CommandRow {
    id: row

    required property Item impress

    Office.CommandButton { command: "SpellDialog"; labelled: true; label: i18n("Spelling") }
    Office.CommandButton { command: "SpellOnline"; labelled: true; label: i18n("Check While Typing") }
    Office.CommandButton { command: "ThesaurusDialog"; labelled: true; label: i18n("Thesaurus") }
    Office.CommandMenuButton {
        command: "LanguageMenu"
        labelled: true
        label: i18n("Language")
        tip: i18n("The language of the objects selected, or of all of them with none selected")
        popup: Menu {
            id: menu
            property string current
            onAboutToShow: Office.Editing.document.call("objects.language", {}, (now) => menu.current = now ?? "")
            Office.OfficeQuery { id: languages; document: Office.Editing.document; script: "writer.languages"; follows: Office.OfficeQuery.Nothing }
            Repeater {
                model: [...(languages.value ?? []), "zxx"]
                Office.CheckEntry {
                    required property string modelData
                    text: modelData === "zxx" ? i18nc("@option:radio no language: a text whose spelling is not checked", "None (Do Not Check Spelling)") : Office.Languages.name(modelData)
                    on: menu.current === modelData
                    onTriggered: Office.Editing.document.call("objects.setLanguage", { language: modelData, title: i18nc("@action:undo", "Language") })
                }
            }
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertAnnotation"; labelled: true; label: i18n("Comment") }
    Office.CommandButton { command: "PreviousAnnotation"; icon.name: "go-up"; label: i18n("Previous Comment"); enabled: row.impress.comments > 0 }
    Office.CommandButton { command: "NextAnnotation"; icon.name: "go-down"; label: i18n("Next Comment"); enabled: row.impress.comments > 0 }
    Office.CommandButton { command: "DeleteAllAnnotation"; icon.name: "edit-clear-all"; labelled: true; label: i18n("Delete All Comments"); enabled: row.impress.comments > 0 }
    Office.CommandSeparator {}
    Office.CommandButton { command: "SetDocumentProperties"; labelled: true; label: i18n("Document Properties") }
}
