// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// The paper the sheet is printed on, and how it fits there.
Office.CommandRow {
    id: row

    required property Item calc
    readonly property var page: pageQuery.value ?? {}
    Office.OfficeQuery { id: pageQuery; document: Office.Editing.document; script: "pages.page"; active: row.visible }

    // Each goes on with what is shown once it is done.
    function call(function_, values) { Office.Editing.document.call("pages." + function_, values, () => pageQuery.refresh()) }
    function setPage(values, title) { row.call("setPage", { values: values, title: title }) }

    Office.PageSizeButton { page: row.page; dialog: "PageFormatDialog"; onAsked: (values, title) => row.setPage(values, title) }
    Office.PageOrientationButton { page: row.page; onAsked: (values, title) => row.setPage(values, title) }
    Office.PageMarginsButton { page: row.page; dialog: "PageFormatDialog"; onAsked: (values, title) => row.setPage(values, title) }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "DefinePrintArea"
        iconName: "document-print"
        labelled: true
        label: i18nc("@action:button what of the sheet is printed", "Print Area")
        popup: Menu {
            id: areas
            readonly property var printed: row.page.printed ?? []
            Office.CheckEntry { text: i18nc("@option:radio what of the sheet is printed", "The Whole Sheet"); on: areas.printed.length === 0; onTriggered: row.call("setPrinted", { how: "all", title: i18n("Print Area") }) }
            Office.CheckEntry { visible: areas.printed.length > 0; height: visible ? implicitHeight : 0; text: areas.printed.join(", "); on: true; onTriggered: row.calc.goTo(areas.printed[0]) }
            MenuSeparator {}
            Office.CommandEntry { command: "DefinePrintArea"; label: i18nc("@action:inmenu", "Print Only Selected Cells"); run: () => row.call("setPrinted", { how: "these", title: i18n("Print Area") }) }
            Office.CommandEntry { command: "AddPrintArea"; label: i18nc("@action:inmenu", "Print Selected Cells Too"); enabled: areas.printed.length > 0; run: () => row.call("setPrinted", { how: "more", title: i18n("Print Area") }) }
            MenuSeparator {}
            Office.CheckEntry { text: i18nc("@option:check when printing", "Selected Rows on Every Page"); on: row.page.rows ?? false; onTriggered: row.call("repeat", { rows: true, on: !on, title: i18n("Rows on Every Page") }) }
            Office.CheckEntry { text: i18nc("@option:check when printing", "Selected Columns on Every Page"); on: row.page.columns ?? false; onTriggered: row.call("repeat", { rows: false, on: !on, title: i18n("Columns on Every Page") }) }
            MenuSeparator {}
            Office.CommandEntry { command: "EditPrintArea"; label: i18nc("@action:inmenu", "Edit…") }
        }
    }
    Office.CommandMenuButton {
        command: "InsertRowBreak"
        iconName: "insert-page-break"
        labelled: true
        label: i18n("Page Break")
        popup: Office.CommandMenu { commands: ["InsertRowBreak", "InsertColumnBreak", "", "DeleteRowbreak", "DeleteColumnbreak", "DeleteAllBreaks", "", { command: "PagebreakMode", label: i18nc("@action:inmenu", "Move Page Breaks…") }] }
    }
    Office.CommandMenuButton {
        id: scaling
        command: "ScalingFactor"
        iconName: "zoom-fit-page"
        labelled: true
        label: i18nc("@action:button the size of a sheet when printed", "Fit on Pages")
        popup: Menu {
            component Way: Office.CheckEntry {
                property int wide: 0
                property int tall: 0
                on: (row.page.wide ?? 0) === wide && (row.page.tall ?? 0) === tall && !row.page.pages
                onTriggered: row.setPage({ ScaleToPagesX: wide, ScaleToPagesY: tall }, scaling.label)
            }
            Repeater {
                model: [100, 75, 50]
                Office.CheckEntry {
                    required property int modelData
                    text: modelData === 100 ? i18nc("@option:radio printed", "Actual Size") : i18nc("@option:radio printed at this size", "%1%", modelData)
                    on: row.page.scale === modelData && !row.page.wide && !row.page.tall && !row.page.pages
                    onTriggered: row.setPage({ PageScale: modelData }, scaling.label)
                }
            }
            MenuSeparator {}
            Way { wide: 1; text: i18nc("@option:radio printed", "One Page Wide") }
            Way { tall: 1; text: i18nc("@option:radio printed", "One Page Tall") }
            Way { wide: 1; tall: 1; text: i18nc("@option:radio printed", "All on One Page") }
            MenuSeparator {}
            Office.CommandEntry { command: "PageFormatDialog"; label: i18n("Other…") }
        }
    }
    Office.CommandMenuButton {
        id: along
        command: "PrintGridlines"
        iconName: "show-grid"
        labelled: true
        label: i18nc("@action:button what is printed with the cells", "Print Too")
        popup: Menu {
            Office.CheckEntry { text: i18nc("@option:check printed too", "Grid Lines"); on: row.page.grid ?? false; onTriggered: row.setPage({ PrintGrid: !on }, along.label) }
            Office.CheckEntry { text: i18nc("@option:check printed too", "Column and Row Headers"); on: row.page.headings ?? false; onTriggered: row.setPage({ PrintHeaders: !on }, along.label) }
            Office.CheckEntry { text: i18nc("@option:check printed too, of a page", "Header"); on: row.page.header ?? false; onTriggered: row.setPage({ HeaderIsOn: !on }, text) }
            Office.CheckEntry { text: i18nc("@option:check printed too, of a page", "Footer"); on: row.page.footer ?? false; onTriggered: row.setPage({ FooterIsOn: !on }, text) }
        }
    }
    Office.CommandMenuButton {
        id: center
        command: "CenterOnPage"
        iconName: "align-horizontal-center"
        labelled: true
        label: i18nc("@action:button of a printed sheet", "Center on Page")
        popup: Menu {
            Office.CheckEntry { text: i18nc("@option:check center", "Between Left and Right"); on: row.page.across ?? false; onTriggered: row.setPage({ CenterHorizontally: !on }, center.label) }
            Office.CheckEntry { text: i18nc("@option:check center", "Between Top and Bottom"); on: row.page.down ?? false; onTriggered: row.setPage({ CenterVertically: !on }, center.label) }
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "EditHeaderAndFooter"; icon.name: "office-page-header"; labelled: true; label: i18n("Header and Footer…") }
    Office.CommandButton { command: "PageFormatDialog"; labelled: true; label: i18n("Page Style…") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "SheetRightToLeft"; icon.name: "format-text-direction-rtl"; labelled: true; label: i18n("Right to Left"); on: row.calc.modes.backward ?? false }
    Office.CommandButton { command: "ThemeDialog"; icon.name: "color-management"; labelled: true; label: i18nc("@action:button the colors of a document", "Theme…") }
}
