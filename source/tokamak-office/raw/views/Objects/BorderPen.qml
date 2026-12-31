// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// The line borders are drawn with, and the borders there are to draw: `lines` as engine/scripts/borders.mjs has them.
QtObject {
    id: pen

    // Of com.sun.star.table.BorderLineStyle, and its width in 1/100 mm.
    readonly property var styles: [
        { style: 0, width: 26, text: i18nc("@item a line", "Thin") }, { style: 0, width: 53, text: i18nc("@item a line", "Medium") }, { style: 0, width: 88, text: i18nc("@item a line", "Thick") }, { style: 3, width: 88, text: i18nc("@item a line", "Double") },
        { style: 1, width: 26, text: i18nc("@item a line", "Dotted") }, { style: 14, width: 26, text: i18nc("@item a line", "Fine dashes") }, { style: 2, width: 26, text: i18nc("@item a line", "Dashed") }, { style: 16, width: 26, text: i18nc("@item a line", "Dashes and dots") }
    ]
    property var style: pen.styles[0]
    property string color: "#000000"
    readonly property var line: ({ style: pen.style.style, width: pen.style.width, color: pen.color })

    readonly property var groups: [
        { id: "all", icon: "all", text: i18nc("@action:button borders", "All"), lines: ["top", "bottom", "left", "right", "across", "down"] },
        { id: "outside", icon: "external", text: i18nc("@action:button borders", "Outside"), lines: ["top", "bottom", "left", "right"] },
        { id: "inside", icon: "internal", text: i18nc("@action:button borders", "Inside"), lines: ["across", "down"] },
        { id: "across", icon: "internal-horizontal", text: i18nc("@action:button borders", "Between Rows"), lines: ["across"] },
        { id: "down", icon: "internal-vertical", text: i18nc("@action:button borders", "Between Columns"), lines: ["down"] },
        { id: "none", icon: "none", text: i18nc("@action:button borders", "None"), lines: ["top", "bottom", "left", "right", "across", "down", "falling", "rising"] },
        { id: "top", icon: "top", text: i18nc("@action:button borders", "Top"), lines: ["top"] },
        { id: "bottom", icon: "bottom", text: i18nc("@action:button borders", "Bottom"), lines: ["bottom"] },
        { id: "left", icon: "left", text: i18nc("@action:button borders", "Left"), lines: ["left"] },
        { id: "right", icon: "right", text: i18nc("@action:button borders", "Right"), lines: ["right"] },
        { id: "falling", icon: "diagonal-tl-br", text: i18nc("@action:button borders", "Diagonal, Falling"), lines: ["falling"] },
        { id: "rising", icon: "diagonal-bl-tr", text: i18nc("@action:button borders", "Diagonal, Rising"), lines: ["rising"] }
    ]
    // The ones drawn last, that the button in the toolbar draws again.
    property var last: pen.groups[0]
}
