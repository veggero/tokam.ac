// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// The margins of a page.
Office.CommandMenuButton {
    id: root

    // Of the scripts: width, height and margins in 1/100 mm, `landscape`.
    property var page: ({})
    // LibreOffice's properties of a page style to set, and what the step is called.
    signal asked(var values, string title)
    // Where the rest is.
    property string dialog: "PageDialog"
    readonly property var margins: [
        { text: i18nc("margins of a page", "None"), side: 0, top: 0 }, { text: i18nc("margins of a page", "Narrow"), side: 1270, top: 1270 }, { text: i18nc("margins of a page", "Moderate"), side: 1905, top: 2540 },
        { text: i18nc("margins of a page", "Normal"), side: 2000, top: 2000 }, { text: i18nc("margins of a page", "Comfortable"), side: 2540, top: 2540 }, { text: i18nc("margins of a page", "Wide"), side: 5080, top: 2540 }
    ]

    command: "PageMargin"
    iconName: "distribute-horizontal-margin"
    label: i18nc("@action:button of a page", "Margins")
    labelled: true
    popup: Menu {
        Repeater {
            model: root.margins
            Office.CheckEntry {
                required property var modelData
                text: modelData.side === modelData.top ? i18nc("margins: their name, their width and its unit", "%1 (%2 %3)", modelData.text, Office.Units.measure(modelData.side), Office.Units.name)
                    : i18nc("margins: their name, sides, top and bottom and their unit", "%1 (%2, %3 %4)", modelData.text, Office.Units.measure(modelData.side), Office.Units.measure(modelData.top), Office.Units.name)
                on: Office.Units.near(root.page.left, modelData.side) && Office.Units.near(root.page.right, modelData.side) && Office.Units.near(root.page.top, modelData.top) && Office.Units.near(root.page.bottom, modelData.top)
                onTriggered: root.asked({ LeftMargin: modelData.side, RightMargin: modelData.side, TopMargin: modelData.top, BottomMargin: modelData.top }, i18n("Margins"))
            }
        }
        MenuSeparator {}
        Office.CommandEntry { command: root.dialog; label: i18n("Other…") }
    }
}
