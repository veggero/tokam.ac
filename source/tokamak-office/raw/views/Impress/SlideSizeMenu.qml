// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// How large the slides are: what is on them grows and shrinks with them.
Menu {
    id: menu

    required property Office.Slides slides
    Repeater {
        model: [
            { text: i18nc("@item:inmenu a size of slides", "Widescreen (16:9)"), width: 28000, height: 15750 },
            { text: i18nc("@item:inmenu a size of slides", "Laptop (16:10)"), width: 28000, height: 17500 },
            { text: i18nc("@item:inmenu a size of slides", "Standard (4:3)"), width: 28000, height: 21000 },
            { text: i18nc("@item:inmenu a size of slides", "Upright (9:16)"), width: 15750, height: 28000 },
            { text: i18nc("@item:inmenu a size of slides", "Square"), width: 21000, height: 21000 },
            { text: i18nc("@item:inmenu a size of slides", "A4 Paper"), width: 29700, height: 21000 },
            { text: i18nc("@item:inmenu a size of slides", "Letter Paper"), width: 27940, height: 21590 }
        ]
        Office.CheckEntry {
            required property var modelData
            text: modelData.text
            on: Math.abs(menu.slides.size.width - modelData.width) < 10 && Math.abs(menu.slides.size.height - modelData.height) < 10
            onTriggered: menu.slides.document.run("AttributePageSize", { "AttributePageSize.Width": modelData.width, "AttributePageSize.Height": modelData.height })
        }
    }
    MenuSeparator {}
    Office.MenuEntry { text: i18nc("@action:inmenu", "Slide Properties…"); icon.name: "configure"; onTriggered: menu.slides.document.run("SlideSetup") }
}
