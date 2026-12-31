// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// LibreOffice's layouts of slides, by its numbers for them. `boxes` is where things are on each: [kind, x, y, width, height] in hundredths.
QtObject {
    id: root

    readonly property var title: ["title", 8, 9, 84, 14]
    readonly property var all: [
        { id: 0, text: i18nc("@item a layout of a slide", "Title Slide"), boxes: [["title", 14, 33, 72, 16], ["text", 28, 58, 44, 9]] },
        { id: 1, text: i18nc("@item a layout of a slide", "Title and Content"), boxes: [root.title, ["box", 8, 33, 84, 57]] },
        { id: 3, text: i18nc("@item a layout of a slide", "Two Contents"), boxes: [root.title, ["box", 8, 33, 40, 57], ["box", 52, 33, 40, 57]] },
        { id: 19, text: i18nc("@item a layout of a slide", "Title Only"), boxes: [root.title] },
        { id: 32, text: i18nc("@item a layout of a slide", "Centered Text"), boxes: [["title", 20, 42, 60, 16]] },
        { id: 20, text: i18nc("@item a layout of a slide", "Blank"), boxes: [] },
        { id: 12, text: i18nc("@item a layout of a slide", "Content and Two"), boxes: [root.title, ["box", 8, 33, 40, 57], ["box", 52, 33, 40, 26], ["box", 52, 64, 40, 26]] },
        { id: 15, text: i18nc("@item a layout of a slide", "Two and Content"), boxes: [root.title, ["box", 8, 33, 40, 26], ["box", 8, 64, 40, 26], ["box", 52, 33, 40, 57]] },
        { id: 14, text: i18nc("@item a layout of a slide", "Stacked Contents"), boxes: [root.title, ["box", 8, 33, 84, 26], ["box", 8, 64, 84, 26]] },
        { id: 16, text: i18nc("@item a layout of a slide", "Two over Content"), boxes: [root.title, ["box", 8, 33, 40, 26], ["box", 52, 33, 40, 26], ["box", 8, 64, 84, 26]] },
        { id: 18, text: i18nc("@item a layout of a slide", "Four Contents"), boxes: [root.title, ["box", 8, 33, 40, 26], ["box", 52, 33, 40, 26], ["box", 8, 64, 40, 26], ["box", 52, 64, 40, 26]] },
        { id: 34, text: i18nc("@item a layout of a slide", "Six Contents"), boxes: [root.title, ["box", 8, 33, 25, 26], ["box", 37.5, 33, 25, 26], ["box", 67, 33, 25, 26], ["box", 8, 64, 25, 26], ["box", 37.5, 64, 25, 26], ["box", 67, 64, 25, 26]] }
    ]
    readonly property var vertical: [
        { id: 28, text: i18nc("@item a layout of a slide", "Vertical Title"), boxes: [["title", 80, 9, 12, 81], ["box", 8, 9, 66, 81]] },
        { id: 27, text: i18nc("@item a layout of a slide", "Vertical, Stacked"), boxes: [["title", 80, 9, 12, 81], ["box", 8, 9, 66, 38], ["box", 8, 52, 66, 38]] },
        { id: 29, text: i18nc("@item a layout of a slide", "Vertical Text"), boxes: [root.title, ["box", 8, 33, 84, 57]] },
        { id: 30, text: i18nc("@item a layout of a slide", "Vertical, Contents"), boxes: [root.title, ["box", 8, 33, 40, 57], ["box", 52, 33, 40, 57]] }
    ]
}
