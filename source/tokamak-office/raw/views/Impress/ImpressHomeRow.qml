// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Slides, and what the text on them looks like.
Office.CommandRow {
    id: row

    required property Item impress

    Office.NewSlideButton { slides: row.impress.slides }
    Office.CommandMenuButton {
        property bool shown: !row.impress.slides.masters
        command: "AssignLayout"
        iconName: "view-grid"
        label: i18nc("@action:button how things are laid out on a slide", "Layout")
        tip: i18n("How things are laid out on the slide")
        popup: Office.LayoutPopover { current: row.impress.slides.now.layout ?? -1; onPicked: (entry) => row.impress.slides.layOut(entry.id) }
    }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "Paste"
        split: true
        popup: Office.CommandMenu { commands: ["PasteUnformatted", "PasteSpecial"] }
    }
    Office.CommandButton { command: "Cut" }
    Office.CommandButton { command: "Copy" }
    Office.CommandButton { command: "FormatPaintbrush"; label: i18n("Copy Formatting") }
    Office.CommandSeparator {}
    Office.FontNameBox {}
    Office.FontSizeBox {}
    Office.CommandButton { command: "Bold" }
    Office.CommandButton { command: "Italic" }
    Office.CommandButton { command: "Underline" }
    Office.CommandButton { command: "Strikeout" }
    Office.ColorCommandButton { command: "Color"; label: i18n("Text Color") }
    Office.ColorCommandButton { command: "CharBackColor"; label: i18n("Highlight Color"); noneText: i18nc("no color", "None"); lastColor: "#fff176" }
    Office.CommandMenuButton {
        command: "FontDialog"
        iconName: "format-font-size-more"
        label: i18nc("@action:button capitals, outlines and the like", "Text Effects")
        tip: label
        popup: Office.CommandMenu {
            commands: ["Grow", "Shrink", "", "SuperScript", "SubScript", "UnderlineDouble", "Overline", "OutlineFont", "Shadowed", "SmallCaps", "", "ChangeCaseToSentenceCase", "ChangeCaseToTitleCase", "ChangeCaseToUpper", "ChangeCaseToLower", "ChangeCaseToToggleCase", "",
                "SetDefault", "FontDialog", "ParagraphDialog"]
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "LeftPara" }
    Office.CommandButton { command: "CenterPara" }
    Office.CommandButton { command: "RightPara" }
    Office.CommandButton { command: "JustifyPara" }
    Office.CommandMenuButton {
        command: "CellVertCenter"
        iconName: "align-vertical-center"
        label: i18nc("@action:button where a text is in its box", "Text Place")
        tip: i18n("Where the text is in its box")
        popup: Office.CommandMenu { commands: [{ command: "CellVertTop", label: i18nc("@action:inmenu where a text is in its box", "Top") }, { command: "CellVertCenter", label: i18nc("@action:inmenu where a text is in its box", "Middle") }, { command: "CellVertBottom", label: i18nc("@action:inmenu where a text is in its box", "Bottom") }] }
    }
    Office.CommandSeparator {}
    Office.CommandMenuButton { command: "DefaultBullet"; split: true; popup: Office.ListPicker { command: "SetBullet"; model: ["•", "●", "■", "◆", "➢", "➔", "✗", "✔"] } }
    Office.CommandMenuButton { command: "DefaultNumbering"; split: true; popup: Office.ListPicker { command: "SetNumber"; model: ["1)", "1.", "(1)", "I.", "A)", "a)", "(a)", "i."] } }
    Office.CommandButton { command: "OutlineLeft"; label: i18nc("@action:button a line of a list goes a level out", "Raise Level") }
    Office.CommandButton { command: "OutlineRight"; label: i18nc("@action:button a line of a list goes a level in", "Lower Level") }
    Office.CommandMenuButton {
        command: "LineSpacing"
        iconName: "format-line-spacing-double"
        label: i18n("Line Spacing")
        popup: Office.CommandMenu { commands: ["SpacePara1", "SpacePara115", "SpacePara15", "SpacePara2", "", "ParaspaceIncrease", "ParaspaceDecrease"] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "Text"; labelled: true; label: i18nc("@action:button a box of text", "Text"); tip: i18n("Draw a box of text (F2)") }
    Office.CommandMenuButton { command: "BasicShapes"; labelled: true; label: i18nc("@action:button", "Shape"); tip: i18n("Draw a shape"); popup: Office.ShapeGallery {} }
    Office.ArrangeButton {}
    Office.AlignButton {}
}
