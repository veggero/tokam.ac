// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How the document is shown, which changes nothing of it.
Office.CommandRow {
    id: row

    required property Item writer
    readonly property var options: row.writer.viewOptions

    component Option: Office.ToggleButton {
        property string option
        on: row.options[option] ?? false
        onClicked: row.writer.setViewOption(option, !on)
    }

    Repeater {
        model: row.writer.views
        Office.ToggleButton {
            required property int index
            required property var modelData
            text: modelData.text
            icon.name: modelData.icon
            on: row.writer.currentView === index
            onClicked: row.writer.pickView(index)
        }
    }
    Office.CommandSeparator {}
    Office.ToggleButton { text: i18n("Fit Width"); icon.name: "zoom-fit-width"; on: row.writer.view.fit === Office.DocumentView.FitWidth; onClicked: row.writer.view.fit = Office.DocumentView.FitWidth }
    Office.ToggleButton { text: i18n("Fit Page"); icon.name: "zoom-fit-page"; on: row.writer.view.fit === Office.DocumentView.FitPage; onClicked: row.writer.view.fit = Office.DocumentView.FitPage }
    Office.CommandSeparator {}
    Office.ToggleButton { text: i18n("Ruler"); icon.name: "office-ruler"; on: row.writer.rulerShown; onClicked: row.writer.rulerShown = !row.writer.rulerShown }
    Office.CommandButton { command: "ControlCodes"; labelled: true; label: i18n("Formatting Marks") }
    Option { option: "tableBoundaries"; text: i18n("Table Boundaries"); icon.name: "show-grid" }
    Option { option: "hidden"; text: i18n("Hidden Text"); icon.name: "view-hidden" }
    Option { option: "fieldNames"; text: i18n("Field Names"); icon.name: "code-variable" }
    Option { option: "grid"; text: i18n("Grid"); icon.name: "view-grid" }
}
