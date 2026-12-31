// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How a document becomes a PDF. What is chosen here is there again next time,
// but for the pages and the password.
Office.FormDialog {
    id: root

    required property Office.OfficeDocument document
    // { Name: value } of LibreOffice's PDF export.
    signal exportRequested(var options)

    function ask(current) {
        which.current = current
        which.reset()
        password.clear()
        root.open()
    }

    readonly property bool text: root.document.kind === Office.OfficeDocument.Text
    readonly property bool sheet: root.document.kind === Office.OfficeDocument.Spreadsheet
    readonly property bool slides: root.document.kind === Office.OfficeDocument.Presentation
    // The archive formats allow no password.
    readonly property bool archive: kept.version > 0 && kept.version < 10

    lead: leadAction
    title: i18nc("@title:window", "Export “%1” as PDF", root.document.name)
    preferredWidth: Kirigami.Units.gridUnit * 30

    Settings {
        id: kept
        category: "Pdf"
        property int quality: 90
        property int resolution: 300
        property int version: 0
        property bool tagged: true
        property bool outline: true
        property bool links: true
        property bool comments: false
        property bool forms: true
        property bool notesPages: false
        property bool hiddenSlides: false
        property bool sheetOnPage: false
    }

    component Kept: CheckBox {
        id: box
        required property string name
        Office.TickFollows { button: box; on: kept[box.name]; onAsked: (wanted) => kept[box.name] = wanted }
    }

    Kirigami.FormLayout {
        PageChoice {
            id: which
            Kirigami.FormData.label: root.slides ? i18n("Slides:") : i18n("Pages:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            slides: root.slides
        }
        Kept { name: "sheetOnPage"; visible: root.sheet; text: i18n("Each sheet whole on one page") }
        Kept { name: "hiddenSlides"; visible: root.slides; text: i18n("Hidden slides too") }
        Kept { name: "notesPages"; visible: root.slides; text: i18n("Pages with the speaker's notes after the slides") }

        Kirigami.Separator { Kirigami.FormData.isSection: true }

        Office.SettingChoice {
            Kirigami.FormData.label: i18n("Pictures:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            choices: [{ id: 100, text: i18n("As they are") }, { id: 90, text: i18n("JPEG, very good") }, { id: 75, text: i18n("JPEG, good") }, { id: 50, text: i18n("JPEG, small") }]
            value: kept.quality
            onChosen: (id) => kept.quality = id
        }
        Office.SettingChoice {
            Kirigami.FormData.label: i18n("Resolution:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            choices: [{ id: 0, text: i18n("As they are") }].concat([600, 300, 150, 75].map(dpi => ({ id: dpi, text: i18n("Up to %1 DPI", dpi) })))
            value: kept.resolution
            onChosen: (id) => kept.resolution = id
        }
        Office.SettingChoice {
            Kirigami.FormData.label: i18n("Format:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            choices: [{ id: 0, text: i18n("PDF 1.7") }, { id: 20, text: i18n("PDF 2.0") }, { id: 1, text: i18n("PDF/A-1b, for archives") },
                      { id: 2, text: i18n("PDF/A-2b, for archives") }, { id: 3, text: i18n("PDF/A-3b, for archives") }, { id: 4, text: i18n("PDF/A-4, for archives") }]
            value: kept.version
            onChosen: (id) => kept.version = id
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true }

        Kept { name: "tagged"; text: i18n("Structure for screen readers"); Kirigami.FormData.label: i18n("With:") }
        Kept { name: "outline"; text: root.slides ? i18n("Outline of the slides") : root.sheet ? i18n("Outline of the sheets") : i18n("Outline of the headings") }
        Kept { name: "forms"; visible: root.text; text: i18n("Form fields that can be filled in") }
        Kept { name: "comments"; text: i18n("Comments, as notes") }

        Kirigami.Separator { Kirigami.FormData.isSection: true }

        Kirigami.PasswordField {
            id: password
            Kirigami.FormData.label: i18n("Password:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            enabled: !root.archive
            placeholderText: root.archive ? i18n("Not in a PDF for archives") : i18n("Asked to open it")
        }
    }

    function run() {
        let options = {
            Quality: kept.quality === 100 ? 90 : kept.quality,
            UseLosslessCompression: kept.quality === 100,
            ReduceImageResolution: kept.resolution > 0,
            SelectPdfVersion: kept.version,
            UseTaggedPDF: kept.tagged,
            ExportBookmarks: kept.outline,
            ExportFormFields: kept.forms,
            ExportNotes: kept.comments,
            ExportNotesPages: root.slides && kept.notesPages,
            ExportHiddenSlides: root.slides && kept.hiddenSlides,
            SinglePageSheets: root.sheet && kept.sheetOnPage,
        }
        if (kept.resolution > 0) options.MaxImageResolution = kept.resolution
        if (which.range !== "") options.PageRange = which.range
        if (password.text !== "" && !root.archive) {
            options.EncryptFile = true
            options.DocumentOpenPassword = password.text
        }
        root.close()
        root.exportRequested(options)
    }
    customFooterActions: [
        Kirigami.Action {
            id: leadAction
            text: i18n("Export…")
            icon.name: "application-pdf"
            enabled: which.valid
            onTriggered: root.run()
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
