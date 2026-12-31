// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How the objects selected are in a text: what they are held to, and how the text runs around them.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property bool letter: section.look.now.AnchorType === "AS_CHARACTER"
    title: i18nc("@title:group of a picture in a text", "In the Text")
    name: "object.around"

    component Space: Office.ObjectNumber { look: section.look; length: true; least: 0; title: i18nc("@action:undo the empty space around a picture", "Space Around") }

    Office.SettingRow {
        label: i18nc("@label:listbox what a picture moves with", "Moves with")
        Office.ObjectChoice {
            look: section.look
            name: "AnchorType"
            title: i18nc("@action:undo", "Anchor")
            choices: [["AT_PAGE", i18nc("@item a picture moves with", "The page")], ["AT_PARAGRAPH", i18nc("@item a picture moves with", "The paragraph")],
                ["AT_CHARACTER", i18nc("@item a picture moves with", "A character")], ["AS_CHARACTER", i18nc("@item a picture is in a line of text", "The text, as a letter")]]
        }
    }
    Office.SettingRow {
        visible: !section.letter
        label: i18nc("@label:listbox how text runs around a picture", "Text around")
        Office.ObjectChoice {
            look: section.look
            name: "TextWrap"
            title: i18nc("@action:undo", "Wrap")
            choices: [["NONE", i18nc("@item text around a picture", "Above and below")], ["PARALLEL", i18nc("@item text around a picture", "On both sides")], ["DYNAMIC", i18nc("@item text around a picture", "Where it fits")],
                ["LEFT", i18nc("@item text around a picture", "On the left")], ["RIGHT", i18nc("@item text around a picture", "On the right")], ["THROUGH", i18nc("@item text around a picture", "Through it")]]
        }
    }
    Office.SettingRow {
        label: i18nc("@label the empty space around a picture", "Space at sides")
        Space { name: "LeftMargin" }
        Space { name: "RightMargin" }
    }
    Office.SettingRow {
        label: i18nc("@label the empty space around a picture", "Above, below")
        Space { name: "TopMargin" }
        Space { name: "BottomMargin" }
    }
}
