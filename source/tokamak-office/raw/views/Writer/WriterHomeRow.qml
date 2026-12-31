// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What the text looks like.
Office.CommandRow {
    id: row

    Office.CommandMenuButton {
        command: "Paste"
        split: true
        popup: Office.CommandMenu { commands: ["PasteUnformatted", "PasteSpecial"] }
    }
    Office.CommandButton { command: "Cut" }
    Office.CommandButton { command: "Copy" }
    Office.CommandSeparator {}
    Office.FontNameBox {}
    Office.FontSizeBox {}
    Office.CommandSeparator {}
    Office.CommandButton { command: "Bold" }
    Office.CommandButton { command: "Italic" }
    Office.CommandButton { command: "Underline" }
    Office.CommandButton { command: "Strikeout" }
    Office.CommandButton { command: "SuperScript" }
    Office.CommandButton { command: "SubScript" }
    Office.CommandSeparator {}
    Office.ColorCommandButton { command: "FontColor"; label: i18n("Text Color") }
    Office.ColorCommandButton { command: "CharBackColor"; label: i18n("Highlight Color"); noneText: i18nc("no color", "None"); lastColor: "#fff176" }
    Office.CommandButton { command: "ResetAttributes" }
    Office.CommandMenuButton {
        command: "FontDialog"
        iconName: "format-font-size-more"
        label: i18nc("@action:button capitals, outlines and the like", "Text Effects")
        tip: label
        popup: Office.CommandMenu {
            commands: ["UnderlineDouble", "Overline", "OutlineFont", "Shadowed", "SmallCaps", "", "ChangeCaseToSentenceCase", "ChangeCaseToTitleCase", "ChangeCaseToUpper", "ChangeCaseToLower", "ChangeCaseToToggleCase", "", "FontDialog", "ParagraphDialog"]
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "LeftPara" }
    Office.CommandButton { command: "CenterPara" }
    Office.CommandButton { command: "RightPara" }
    Office.CommandButton { command: "JustifyPara" }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "DefaultBullet"
        split: true
        popup: Office.ListPicker { command: "SetBullet"; model: ["•", "●", "■", "◆", "➔", "➢", "✗", "✔"] }
    }
    Office.CommandMenuButton {
        command: "DefaultNumbering"
        split: true
        popup: Office.ListPicker { command: "SetNumber"; model: ["1)", "1.", "(1)", "I.", "A)", "a)", "(a)", "i."] }
    }
    Office.CommandButton { command: "DecrementIndent" }
    Office.CommandButton { command: "IncrementIndent" }
    Office.CommandSeparator {}
    Office.CommandButton { command: "FormatPaintbrush"; labelled: true; label: i18nc("@action:button", "Copy Style") }
    Office.CommandButton { command: "SearchDialog"; labelled: true; label: i18n("Find and Replace"); tip: Office.Keymap.tip(i18n("Find and Replace"), "edit.replace") }
}
