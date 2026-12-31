// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How the values of a sheet are written one line a row.
Office.FormDialog {
    id: root

    required property Office.OfficeDocument document
    // LibreOffice's own line of numbers for it.
    signal exportRequested(string options)

    lead: leadAction
    title: i18nc("@title:window", "Export Comma-Separated Values")
    preferredWidth: Kirigami.Units.gridUnit * 26

    Kirigami.FormLayout {
        ColumnLayout {
            visible: root.document.parts > 1
            Kirigami.FormData.label: i18n("Sheets:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            spacing: Kirigami.Units.smallSpacing
            RadioButton { checked: true; text: i18n("“%1”", root.document.partNames[root.document.part] ?? "") }
            RadioButton { id: every; text: i18n("All, each in a file of its own") }
        }
        Office.SettingChoice {
            id: separator
            property int chosenId: 44
            Kirigami.FormData.label: i18n("Between values:")
            choices: [{ id: 44, text: i18n("Comma") }, { id: 59, text: i18n("Semicolon") }, { id: 9, text: i18n("Tab") }, { id: 124, text: i18n("Vertical bar") }]
            value: separator.chosenId
            onChosen: (id) => separator.chosenId = id
        }
        CheckBox { id: quotes; text: i18n("Quotes around every text") }
        CheckBox { id: shown; checked: true; text: i18n("Numbers and dates as they look in the sheet") }
        CheckBox { id: formulas; text: i18n("Formulas rather than their results") }
    }
    customFooterActions: [
        Kirigami.Action {
            id: leadAction
            text: i18n("Export…")
            icon.name: "text-csv"
            onTriggered: {
                root.close()
                root.exportRequested([separator.chosenId, 34, "UTF-8", 1, "", 0, quotes.checked, true, shown.checked, formulas.checked, false,
                                      every.checked ? -1 : 0].join(","))
            }
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
