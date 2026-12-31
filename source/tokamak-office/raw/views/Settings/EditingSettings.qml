// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How documents answer to typing.
SettingsPage {
    id: root

    // The document on show, whose engine opens LibreOffice's own options.
    property var document: null
    signal optionsRequested()

    defaultsOf: "editing"

    SettingsSection {
        title: i18n("Language")

        SettingsRow {
            text: i18n("New documents are in")
            keywords: i18nc("words the Settings search finds the language by", "language locale dictionary spelling default")
            SettingChoice {
                Layout.preferredWidth: 280
                choices: [{ id: "", text: i18n("The system's language") }].concat(Office.EngineSettings.languages())
                value: Office.AppSettings.language
                onChosen: (id) => Office.AppSettings.language = id
            }
        }
        SettingsRow {
            text: i18n("Check spelling as you type")
            keywords: i18nc("words the Settings search finds spelling by", "spell checker red underline")
            setting: "spelling"
        }
        SettingsRow {
            id: wordsRow
            property var words: Office.EngineSettings.ownWords()
            text: i18n("Your dictionary")
            description: wordsRow.words.length === 0 ? i18n("Words you add while checking spelling are kept here") : i18np("%1 word", "%1 words", wordsRow.words.length)
            keywords: i18nc("words the Settings search finds the dictionary by", "custom user words spelling")
            Button {
                text: i18n("Edit…")
                icon.name: "document-edit"
                onClicked: wordsDialog.load().open()
            }
        }
    }

    SettingsSection {
        title: i18n("Typing")

        SettingsRow {
            text: i18n("Correct as you type")
            description: i18n("Common mistakes, capitals at the start of a sentence, curly quotes, :arrow: and other names of symbols")
            keywords: i18nc("words the Settings search finds autocorrection by", "autocorrect replacement table quotes capitals emoji")
            setting: "autocorrect"
        }
        SettingsRow {
            text: i18n("What is corrected")
            description: i18n("The kinds of corrections, and the words replaced in each language")
            keywords: i18nc("words the Settings search finds the choice of corrections by", "autocorrect options replacement table exceptions quotes dashes links capitals")
            Button {
                text: i18n("Edit…")
                icon.name: "document-edit"
                onClicked: corrections.load().open()
            }
        }
        SettingsRow {
            text: i18n("Format as you type")
            description: i18n("A dash and a space start a list, three hyphens and Enter draw a line")
            keywords: i18nc("words the Settings search finds formatting while typing by", "autoformat list bullets numbering")
            setting: "autoFormat"
        }
        SettingsRow {
            text: i18n("Complete words")
            description: i18n("From those already in the document or the column; Enter takes one")
            keywords: i18nc("words the Settings search finds completion by", "autocomplete suggestion autoinput")
            setting: "autocomplete"
        }
    }

    SettingsSection {
        title: i18n("On screen")

        SettingsRow {
            text: i18n("Measurements in")
            keywords: i18nc("words the Settings search finds the units by", "unit centimeters millimeters inches points ruler")
            SettingChoice {
                choices: [{ id: "", text: i18n("The country's unit") }, { id: "cm", text: i18n("Centimeters") }, { id: "mm", text: i18n("Millimeters") },
                          { id: "in", text: i18n("Inches") }, { id: "pt", text: i18n("Points") }]
                value: Office.AppSettings.units
                onChosen: (id) => Office.AppSettings.units = id
            }
        }
        SettingsRow {
            text: i18n("Smooth scrolling")
            description: i18n("The wheel glides to the next lines rather than jump to them")
            setting: "smoothScrolling"
        }
    }

    SettingsSection {
        title: i18n("LibreOffice")
        visible: !!root.document || Office.EngineSettings.adopted

        SettingsRow {
            visible: !!root.document
            text: i18n("More options")
            description: i18n("LibreOffice's own options, for the documents you open from then on")
            keywords: i18nc("words the Settings search finds LibreOffice's options by", "advanced options libreoffice compatibility formula grid printing")
            Button {
                objectName: "moreOptions"
                text: i18n("Open…")
                icon.name: "configure"
                onClicked: { Office.EngineSettings.openOptions(root.document); root.optionsRequested() }
            }
        }
        SettingsRow {
            visible: Office.EngineSettings.adopted
            text: i18n("Options you changed there")
            Button {
                text: i18n("Use the Defaults")
                icon.name: "edit-undo"
                onClicked: Office.EngineSettings.forgetAdopted()
            }
        }
    }

    Office.DialogLoader {
        id: corrections
        host: root
        sourceComponent: Office.CorrectionsDialog {}
    }
    Office.DialogLoader {
        id: wordsDialog
        host: root
        sourceComponent: WordsDialog {
            words: wordsRow.words
            onWordsChosen: (words) => { Office.EngineSettings.setOwnWords(words); wordsRow.words = Office.EngineSettings.ownWords() }
        }
    }
}
