// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The cells as data: in order, filtered, checked, summed up.
Office.CommandRow {
    id: row

    required property Item calc

    Office.CommandButton { command: "SortAscending"; label: i18n("Sort Ascending") }
    Office.CommandButton { command: "SortDescending"; label: i18n("Sort Descending") }
    Office.CommandButton { command: "DataSort"; labelled: true; label: i18nc("@action:button", "Sort…") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "DataFilterAutoFilter"; labelled: true; label: i18nc("@action:button", "Filter"); on: row.calc.modes.filter ?? false }
    Office.CommandMenuButton {
        command: "DataFilterStandardFilter"
        iconName: "view-filter"
        labelled: true
        label: i18nc("@action:button more ways to filter", "More Filters")
        popup: Office.CommandMenu { commands: ["DataFilterStandardFilter", "DataFilterSpecialFilter", "", "DataFilterRemoveFilter", "ClearAutoFilter", "DataFilterHideAutoFilter"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "Validation"; labelled: true; label: i18nc("@action:button what may be written in cells", "Validity…") }
    Office.CommandButton { command: "HandleDuplicateRecords"; icon.name: "edit-duplicate"; labelled: true; label: i18nc("@action:button", "Duplicates…") }
    Office.CommandButton { command: "TextToColumns"; labelled: true; label: i18nc("@action:button", "Text to Columns…") }
    Office.CommandMenuButton {
        command: "FillSeries"
        iconName: "edit-table-insert-row-under"
        labelled: true
        label: i18nc("@action:button cells from the ones beside them", "Fill")
        popup: Office.CommandMenu { commands: ["FillDown", "FillRight", "FillUp", "FillLeft", "", "FillSeries", "FillTable", "RandomNumberGeneratorDialog"] }
    }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "Group"
        labelled: true
        label: i18nc("@action:button rows or columns that open and close together", "Group")
        popup: Office.CommandMenu { commands: ["Group", "Ungroup", "", "AutoOutline", "ClearOutline", "", "HideDetail", "ShowDetail"] }
    }
    Office.CommandButton { command: "DataSubTotals"; labelled: true; label: i18nc("@action:button", "Subtotals…") }
    Office.CommandButton { command: "DataConsolidate"; icon.name: "merge"; labelled: true; label: i18nc("@action:button", "Consolidate…") }
    Office.CommandMenuButton {
        command: "DataDataPilotRun"
        labelled: true
        label: i18n("Pivot Table")
        popup: Office.CommandMenu { commands: [{ command: "DataDataPilotRun", label: i18n("Insert or Edit Pivot Table…") }, "RecalcPivotTable", "DeletePivotTable"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "DataForm"; icon.name: "view-form"; labelled: true; label: i18nc("@action:button records one at a time", "Form…") }
    Office.CommandMenuButton {
        command: "DefineDBName"
        iconName: "server-database"
        labelled: true
        label: i18nc("@action:button cells known as a table of data, and data from elsewhere", "Database")
        popup: Office.CommandMenu { commands: ["DefineDBName", "SelectDB", "DataAreaRefresh", "", "InsertExternalDataSource", "DataProvider", "DataProviderRefresh", "ManageXMLSource", "", "EditLinks"] }
    }
}
