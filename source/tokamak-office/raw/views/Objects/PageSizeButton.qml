// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// The paper of a page.
Office.CommandMenuButton {
    id: root

    // Of the scripts: width, height and margins in 1/100 mm, `landscape`.
    property var page: ({})
    // LibreOffice's properties of a page style to set, and what the step is called.
    signal asked(var values, string title)
    // Where the rest is.
    property string dialog: "PageDialog"
    readonly property var sizes: [
        { text: "A3", width: 29700, height: 42000 }, { text: "A4", width: 21000, height: 29700 }, { text: "A5", width: 14800, height: 21000 }, { text: "A6", width: 10500, height: 14800 },
        { text: "B5", width: 17600, height: 25000 },
        { text: i18nc("a size of paper", "Letter"), width: 21590, height: 27940 }, { text: i18nc("a size of paper", "Legal"), width: 21590, height: 35560 }, { text: i18nc("a size of paper", "Tabloid"), width: 27940, height: 43180 }
    ]

    command: "AttributePageSize"
    label: i18nc("@action:button of a page", "Size")
    labelled: true
    popup: Menu {
        Repeater {
            model: root.sizes
            Office.CheckEntry {
                required property var modelData
                readonly property var size: root.page.landscape ? { width: modelData.height, height: modelData.width } : modelData
                text: i18nc("a paper's name, its width, height and their unit", "%1 (%2 × %3 %4)", modelData.text, Office.Units.measure(modelData.width), Office.Units.measure(modelData.height), Office.Units.name)
                on: Office.Units.near(root.page.width, size.width) && Office.Units.near(root.page.height, size.height)
                onTriggered: root.asked({ Width: size.width, Height: size.height }, i18n("Page Size"))
            }
        }
        MenuSeparator {}
        Office.CommandEntry { command: root.dialog; label: i18n("Other…") }
    }
}
