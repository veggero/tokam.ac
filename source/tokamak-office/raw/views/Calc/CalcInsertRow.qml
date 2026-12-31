// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What goes in the sheet.
Office.CommandRow {
    id: row

    required property Item calc

    function field(command, name) {
        const document = Office.Editing.document
        if (document.context === "EditCell") document.run(command)
        else document.call("calc.insertField", { name, title: i18n("Insert Field") })
    }

    Office.CommandButton { command: "InsertObjectChart"; labelled: true; label: i18n("Chart") }
    Office.CommandButton { command: "DataDataPilotRun"; labelled: true; label: i18n("Pivot Table") }
    Office.CommandButton { command: "InsertSparkline"; icon.name: "office-chart-line"; labelled: true; label: i18nc("@action:button a chart in a cell", "Sparkline") }
    Office.CommandSeparator {}
    Office.PictureButton {}
    Office.CommandButton { command: "DrawText"; labelled: true; label: i18n("Text Box") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "HyperlinkDialog"; labelled: true; label: i18n("Link") }
    Office.CommandButton { command: "InsertAnnotation"; labelled: true; label: i18n("Comment"); run: () => row.calc.comment() }
    Office.CommandSeparator {}
    Office.CommandButton { command: "EditHeaderAndFooter"; icon.name: "office-page-header"; labelled: true; label: i18n("Header and Footer") }
    Office.CommandMenuButton {
        command: "InsertFieldCtrl"
        labelled: true
        label: i18nc("@action:button a date, the time, the name of the sheet…", "Field")
        // LibreOffice puts the last three only in a cell that is being written.
        popup: Office.CommandMenu {
            commands: ["InsertCurrentDate", "InsertCurrentTime", "", { command: "InsertFieldDateVariable", run: () => row.field("InsertFieldDateVariable", "DateTime") },
                { command: "InsertFieldSheet", run: () => row.field("InsertFieldSheet", "SheetName") }, { command: "InsertFieldDocTitle", run: () => row.field("InsertFieldDocTitle", "DocInfo.Title") }]
        }
    }
    Office.CommandButton { command: "InsertSymbol"; labelled: true; label: i18n("Special Character") }
    Office.CommandMenuButton {
        command: "InsertObject"
        labelled: true
        label: i18nc("@action:button more kinds of things to insert", "More")
        iconName: "insert-more-mark"
        popup: Office.CommandMenu { commands: ["InsertObjectStarMath", { command: "InsertObject", label: i18n("Object…") }, { command: "FontworkGalleryFloater", label: i18n("Fontwork…") }, "InsertQrCode", "InsertSignatureLine", "", "InsertSheetFromFile", { command: "InsertExternalDataSource", label: i18n("Table from Another File…") }] }
    }
}
