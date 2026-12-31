// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// How the text of the objects selected sits in them.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property var now: section.look.now
    title: i18nc("@title:group how the text of a shape sits in it", "Text")
    name: "object.text"

    component Number: Office.ObjectNumber { look: section.look }

    readonly property var places: [["TOP", "align-vertical-top", i18nc("@info:tooltip where a text is in its shape", "Top")], ["CENTER", "align-vertical-center", i18nc("@info:tooltip where a text is in its shape", "Middle")],
        ["BOTTOM", "align-vertical-bottom", i18nc("@info:tooltip where a text is in its shape", "Bottom")]]
    Office.SettingRow {
        label: i18nc("@label where a text is in its shape", "Place")
        Office.JoinedButtons {
            fill: true
            Layout.fillWidth: true
            model: section.places.map(place => ({ icon: place[1], tip: place[2] }))
            currentIndex: section.places.findIndex(place => place[0] === section.now.TextVerticalAdjust)
            onActivated: (index) => section.look.set({ TextVerticalAdjust: section.places[index][0] }, i18nc("@action:undo", "Place of the Text"))
        }
    }
    Office.SettingRow {
        label: i18nc("@label:listbox what is done when a text does not fit in its shape", "Fit")
        Office.OptionsCombo {
            readonly property var ways: [{ TextFitToSize: "NONE", TextAutoGrowHeight: false }, { TextFitToSize: "NONE", TextAutoGrowHeight: true }, { TextFitToSize: "AUTOFIT", TextAutoGrowHeight: false }, { TextFitToSize: "PROPORTIONAL", TextAutoGrowHeight: false }]
            options: [i18nc("@item when a text does not fit", "Leave as it is"), i18nc("@item when a text does not fit", "Grow the shape"), i18nc("@item when a text does not fit", "Shrink the text"), i18nc("@item when a text does not fit", "Stretch the text")]
            readonly property string fit: section.now.TextFitToSize ?? ""
            storedIndex: section.now.TextFitToSize === null || section.now.TextAutoGrowHeight === null ? -1 : fit === "AUTOFIT" ? 2 : fit === "NONE" || fit === "" ? (section.now.TextAutoGrowHeight ? 1 : 0) : 3
            detail: storedIndex < 0 ? i18nc("@info several values that differ", "Mixed") : ""
            Accessible.name: i18nc("@label:listbox what is done when a text does not fit in its shape", "Fit")
            onActivated: (index) => section.look.set(ways[index], i18nc("@action:undo", "Fit of the Text"))
        }
    }
    Office.ObjectSwitch { look: section.look; name: "TextWordWrap"; text: i18nc("@option:check of a text in a shape", "Wrap lines") }
    Office.SettingRow {
        label: i18nc("@label space at the sides of a text in its shape", "Left, right")
        Number { name: "TextLeftDistance"; length: true; least: 0; title: i18nc("@action:undo", "Margin of the Text") }
        Number { name: "TextRightDistance"; length: true; least: 0; title: i18nc("@action:undo", "Margin of the Text") }
    }
    Office.SettingRow {
        label: i18nc("@label space over and under a text in its shape", "Above, below")
        Number { name: "TextUpperDistance"; length: true; least: 0; title: i18nc("@action:undo", "Margin of the Text") }
        Number { name: "TextLowerDistance"; length: true; least: 0; title: i18nc("@action:undo", "Margin of the Text") }
    }
    Office.SettingRow {
        visible: section.now.Columns !== undefined
        label: (section.now.Columns?.count ?? 1) > 1 ? i18nc("@label columns of a text, and the space between them", "Columns, gap") : i18nc("@label of a text", "Columns")
        Office.ObjectNumber {
            look: section.look; name: "Columns"; part: "count"; format: ({ integer: true }); least: 1; most: 16; title: i18nc("@action:undo", "Columns")
        }
        Number { visible: (section.now.Columns?.count ?? 1) > 1; name: "Columns"; part: "gap"; length: true; least: 0; title: i18nc("@action:undo", "Space Between Columns") }
    }
    Office.SettingRow {
        label: i18nc("@label:listbox which way a text is written", "Direction")
        Office.ObjectChoice {
            look: section.look
            name: "TextWritingMode"
            title: i18nc("@action:undo", "Text Direction")
            choices: [["LR_TB", i18nc("@item which way a text is written", "Left to right")], ["RL_TB", i18nc("@item which way a text is written", "Right to left")], ["TB_RL", i18nc("@item which way a text is written", "Top to bottom")]]
        }
    }
}
