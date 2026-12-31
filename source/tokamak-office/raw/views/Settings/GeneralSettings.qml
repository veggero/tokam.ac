// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Office as Office

// How the application starts, keeps work safe and saves it.
SettingsPage {
    id: root

    defaultsOf: "general"

    component FormatRow: SettingsRow {
        id: row
        required property string format
        required property var formats
        keywords: i18nc("words the Settings search finds the default formats by", "save as format word excel powerpoint opendocument")
        SettingChoice {
            Layout.preferredWidth: 240
            choices: row.formats.map(f => ({ id: f, text: i18nc("a file format and its extension", "%1 (.%2)", Office.FileFormats.formatName(f), f) }))
            value: Office.AppSettings[row.format]
            onChosen: (id) => Office.AppSettings[row.format] = id
        }
    }

    SettingsSection {
        title: i18n("Starting up")

        SettingsRow {
            text: i18n("When Tokamak Office starts")
            keywords: i18nc("words the Settings search finds this by", "startup welcome screen reopen last document empty")
            SettingChoice {
                Layout.preferredWidth: 240
                choices: [{ id: "welcome", text: i18n("Show the welcome screen") },
                          { id: "last", text: i18n("Reopen the last documents") },
                          { id: "empty", text: i18n("Start an empty text document") }]
                value: Office.AppSettings.startup
                onChosen: (id) => Office.AppSettings.startup = id
            }
        }
        SettingsRow {
            text: i18n("Recent documents")
            description: i18np("%1 document in the list", "%1 documents in the list", Office.RecentFiles.entries.length)
            keywords: i18nc("words the Settings search finds this by", "history clear forget privacy")
            Button {
                text: i18n("Clear…")
                icon.name: "edit-clear-history"
                enabled: Office.RecentFiles.entries.length > 0
                onClicked: clearPrompt.open()
            }
        }
    }

    SettingsSection {
        title: i18n("You")
        note: i18n("Comments and recorded changes carry this name.")

        SettingsRow {
            text: i18n("Name")
            keywords: i18nc("words the Settings search finds the name by", "author user comments changes")
            TextField {
                objectName: "authorField"
                Layout.preferredWidth: 240
                text: Office.AppSettings.author
                placeholderText: Office.SystemInfo.userName
                onEditingFinished: Office.AppSettings.author = text.trim()
            }
        }
        SettingsRow {
            text: i18n("Initials")
            TextField {
                Layout.preferredWidth: 90
                text: Office.AppSettings.initials
                placeholderText: Office.SystemInfo.initialsOf(Office.AppSettings.author || Office.SystemInfo.userName)
                onEditingFinished: Office.AppSettings.initials = text.trim()
            }
        }
    }

    SettingsSection {
        title: i18n("Saving")

        SettingsRow {
            text: i18n("Autosave")
            description: Office.AppSettings.autosaveSeconds > 0 ? i18n("A copy is kept aside; your file changes only when you save it")
                                                                : i18n("Changes not saved are lost if the application crashes")
            keywords: i18nc("words the Settings search finds Autosave by", "recovery save backup")
            SettingChoice {
                choices: [{ id: 30, text: i18n("Every 30 seconds") }, { id: 60, text: i18n("Every minute") },
                          { id: 120, text: i18n("Every 2 minutes") }, { id: 300, text: i18n("Every 5 minutes") },
                          { id: 0, text: i18n("Never") }]
                value: Office.AppSettings.autosaveSeconds
                onChosen: (id) => Office.AppSettings.autosaveSeconds = id
            }
        }
        FormatRow { text: i18n("New text documents"); format: "textFormat"; formats: ["odt", "docx"] }
        FormatRow { text: i18n("New spreadsheets"); format: "sheetFormat"; formats: ["ods", "xlsx"] }
        FormatRow { text: i18n("New presentations"); format: "slidesFormat"; formats: ["odp", "pptx"] }
        SettingsRow {
            text: i18n("Ask before saving in another format")
            description: i18n("When a document may have something the format has no place for")
            setting: "asksFormat"
        }
    }

    Office.ConfirmDialog {
        id: clearPrompt
        title: i18n("Clear the recent documents?")
        subtitle: i18n("The documents themselves stay where they are.")
        confirmText: i18n("Clear")
        confirmIcon: "edit-clear-history"
        onConfirmed: Office.RecentFiles.clear()
    }
}
