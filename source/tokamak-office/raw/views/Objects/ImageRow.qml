// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The commands of the picture selected.
Office.CommandRow {
    id: row
    readonly property bool inText: Office.Editing.document?.kind === Office.OfficeDocument.Text

    Office.CommandButton { command: "ChangePicture"; labelled: true; label: i18nc("@action:button another picture in its place", "Replace…") }
    Office.CommandButton { command: "Crop"; labelled: true; on: !!Office.Editing.view?.object.isCropMode }
    Office.CommandButton { command: "CompressGraphic"; labelled: true; label: i18nc("@action:button make a picture's file smaller", "Compress…") }
    Office.CommandButton { command: "SaveGraphic"; labelled: true; label: i18nc("@action:button a picture, as a file of its own", "Save As…") }
    Office.CommandSeparator {}
    Office.WrapButton { property bool shown: row.inText }
    Office.ArrangeButton {}
    Office.AlignButton {}
    Office.TurnButton {}
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "GraphicFilterToolbox"
        iconName: "view-filter"
        label: i18nc("@action:button effects on a picture", "Filter")
        labelled: true
        popup: Office.CommandMenu { commands: ["GraphicFilterInvert", "GraphicFilterSmooth", "GraphicFilterSharpen", "GraphicFilterRemoveNoise", "GraphicFilterSolarize", "GraphicFilterSepia", "GraphicFilterPoster", "GraphicFilterPopart", "GraphicFilterRelief", "GraphicFilterMosaic", "GraphicFilterSobel"] }
    }
    Office.CommandButton { property bool shown: Office.Editing.document?.kind === Office.OfficeDocument.Presentation; command: "AnimationEffects"; icon.name: "input-mouse"; labelled: true; label: i18nc("@action:button what a click on the object does in the slide show", "On Click…"); tip: i18n("What a click on it does in the slide show") }
    Office.CommandButton { command: "InsertCaptionDialog"; labelled: true; property bool shown: row.inText }
    Office.CommandButton { command: "ObjectTitleDescription"; labelled: true; icon.name: "preferences-desktop-accessibility-symbolic"; label: i18nc("@action:button what the picture says for people who do not see it", "Alt Text…") }
    Office.CommandButton { command: row.inText ? "GraphicDialog" : "TransformDialog"; icon.name: "configure"; labelled: true; label: i18nc("@action:button", "Properties…") }
}
