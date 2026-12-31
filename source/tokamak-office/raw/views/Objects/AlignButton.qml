// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Puts the objects selected in line with each other, or one with its slide or page; or the same way apart.
Office.CommandMenuButton {
    command: "ObjectAlignLeft"
    label: i18nc("@action:button objects with each other", "Align")
    labelled: true
    tip: i18n("Align the objects selected with each other, or one with the slide or the page")
    popup: Office.CommandMenu {
        commands: [{ command: "ObjectAlignLeft", label: i18nc("@action:inmenu align objects", "Left") }, { command: "AlignCenter", label: i18nc("@action:inmenu align objects", "Center") }, { command: "ObjectAlignRight", label: i18nc("@action:inmenu align objects", "Right") }, "",
            { command: "AlignUp", label: i18nc("@action:inmenu align objects", "Top") }, { command: "AlignMiddle", label: i18nc("@action:inmenu align objects", "Middle") }, { command: "AlignDown", label: i18nc("@action:inmenu align objects", "Bottom") },
            ...(Office.Editing.document.kind === Office.OfficeDocument.Text ? [] : ["",
                { command: "DistributeHorzDistance", label: i18nc("@action:inmenu space objects", "Same Space Between, Across") }, { command: "DistributeVertDistance", label: i18nc("@action:inmenu space objects", "Same Space Between, Down") },
                { command: "DistributeHorzCenter", label: i18nc("@action:inmenu space objects", "Centers as Far Apart, Across") }, { command: "DistributeVertCenter", label: i18nc("@action:inmenu space objects", "Centers as Far Apart, Down") }])]
    }
}
