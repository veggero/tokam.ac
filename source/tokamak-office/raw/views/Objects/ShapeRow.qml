// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The commands of the shapes selected.
Office.CommandRow {
    id: row
    readonly property int kind: Office.Editing.document?.kind ?? Office.OfficeDocument.Text
    readonly property bool inText: row.kind === Office.OfficeDocument.Text
    readonly property bool onSlide: row.kind === Office.OfficeDocument.Presentation

    Office.ColorCommandButton { command: "FillColor"; label: i18n("Fill Color"); noneText: i18nc("no color", "None"); lastColor: "#3daee9" }
    Office.ColorCommandButton { command: "XLineColor"; label: i18n("Line Color"); noneText: i18nc("no color", "None"); lastColor: "#2a2e32" }
    Office.CommandButton { command: "FormatArea"; labelled: true; label: i18nc("@action:button the fill of a shape", "Fill…") }
    Office.CommandButton { command: "FormatLine"; labelled: true; label: i18nc("@action:button the outline of a shape", "Line…") }
    Office.CommandButton { command: "FillShadow"; labelled: true }
    Office.CommandSeparator {}
    Office.WrapButton { property bool shown: row.inText }
    Office.ArrangeButton {}
    Office.AlignButton {}
    Office.TurnButton {}
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        property bool shown: row.onSlide
        command: "Merge"
        iconName: "path-union"
        labelled: true
        label: i18nc("@action:button make one shape of several", "Combine")
        tip: i18n("Make one shape of those selected")
        popup: Office.CommandMenu {
            commands: [{ command: "Merge", label: i18nc("@action:inmenu one shape as large as several", "Unite") }, { command: "Substract", label: i18nc("@action:inmenu cut shapes out of the one behind", "Subtract") }, { command: "Intersect", label: i18nc("@action:inmenu what shapes have in common", "Intersect") }, { command: "Combine", label: i18nc("@action:inmenu one shape of several, with holes where they overlap", "Exclude") }, "",
                { command: "Dismantle", label: i18nc("@action:inmenu a combined shape into those it was made of", "Split") }, { command: "Connect", label: i18nc("@action:inmenu the ends of lines", "Join Lines") }, { command: "Break", label: i18nc("@action:inmenu a line into its pieces", "Break Lines") }]
        }
    }
    Office.CommandMenuButton {
        property bool shown: row.onSlide
        command: "ChangeBezier"
        iconName: "path-mode-bezier"
        labelled: true
        label: i18nc("@action:button a shape into another kind of thing", "Convert")
        tip: i18n("Make another kind of object of the shape")
        popup: Office.CommandMenu {
            commands: [{ command: "ChangeBezier", label: i18nc("@action:inmenu convert to", "To Curve") }, { command: "ChangePolygon", label: i18nc("@action:inmenu convert to", "To Polygon") }, { command: "convert_to_contour", label: i18nc("@action:inmenu convert to", "To Outline") }, "",
                { command: "ConvertInto3D", label: i18nc("@action:inmenu convert to", "To 3D") }, { command: "ConvertInto3DLathe", label: i18nc("@action:inmenu convert to", "To 3D Turned Around") }, "",
                { command: "ConvertIntoBitmap", label: i18nc("@action:inmenu convert to", "To Picture") }]
        }
    }
    Office.CommandButton { property bool shown: row.onSlide; command: "AnimationEffects"; icon.name: "input-mouse"; labelled: true; label: i18nc("@action:button what a click on the object does in the slide show", "On Click…"); tip: i18n("What a click on it does in the slide show") }
    Office.CommandButton { command: "ObjectTitleDescription"; labelled: true; icon.name: "preferences-desktop-accessibility-symbolic"; label: i18nc("@action:button what the picture says for people who do not see it", "Alt Text…") }
    Office.CommandButton { command: "TransformDialog"; labelled: true; label: i18nc("@action:button", "Position and Size…") }
}
