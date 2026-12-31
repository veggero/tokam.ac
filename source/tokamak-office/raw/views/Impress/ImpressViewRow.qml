// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How the slides are shown, which changes nothing of them.
Office.CommandRow {
    id: row

    required property Item impress
    readonly property Item view: row.impress.view

    Repeater {
        model: row.impress.views
        Office.ToggleButton {
            required property int index
            required property var modelData
            text: modelData.text
            icon.name: modelData.icon
            on: row.impress.currentView === index
            onClicked: row.impress.pickView(index)
        }
    }
    Office.CommandSeparator {}
    Office.ToggleButton { text: i18n("Fit Slide"); icon.name: "zoom-fit-page"; on: row.view.fit === Office.DocumentView.FitPage; onClicked: row.view.fit = Office.DocumentView.FitPage }
    Office.ToggleButton { text: i18n("Fit Width"); icon.name: "zoom-fit-width"; on: row.view.fit === Office.DocumentView.FitWidth; onClicked: row.view.fit = Office.DocumentView.FitWidth }
    Office.CommandSeparator {}
    Office.ToggleButton { text: i18n("Notes Under the Slide"); icon.name: "view-pim-notes"; on: row.impress.notesShown; onClicked: row.impress.notesShown = !row.impress.notesShown }
    Office.ToggleButton { text: i18nc("@action:button", "Edit Masters"); icon.name: "document-edit"; on: row.impress.slides.masters; onClicked: row.impress.editMasters(!on) }
    Office.CommandSeparator {}
    Office.CommandButton { command: "GridVisible"; labelled: true; label: i18n("Grid") }
    Office.CommandButton { command: "GridUse"; icon.name: "snap-to-grid"; labelled: true; label: i18n("Snap to Grid") }
    Office.CommandButton { command: "HelplinesVisible"; labelled: true; label: i18n("Guides") }
    Office.CommandButton { command: "HelplinesMove"; icon.name: "snap-guideline"; labelled: true; label: i18n("Guides While Moving") }
}
