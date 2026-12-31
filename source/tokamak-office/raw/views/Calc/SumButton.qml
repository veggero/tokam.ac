// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Writes the sum of the cells above or beside, or something else of them.
Office.CommandMenuButton {
    command: "AutoSum"
    split: true
    labelled: true
    label: i18nc("@action:button", "Sum")
    popup: Office.CommandMenu {
        commands: [
            { command: "AutoSum", label: i18nc("@action:inmenu of the cells above", "Sum") }, { command: "AutoSum", arguments: { Function: "average" }, label: i18nc("@action:inmenu of the cells above", "Average") },
            { command: "AutoSum", arguments: { Function: "count" }, label: i18nc("@action:inmenu of the cells above", "Count of Numbers") }, { command: "AutoSum", arguments: { Function: "min" }, label: i18nc("@action:inmenu of the cells above", "Smallest") },
            { command: "AutoSum", arguments: { Function: "max" }, label: i18nc("@action:inmenu of the cells above", "Largest") }, "", { command: "FunctionDialog", label: i18nc("@action:inmenu", "Other Function…") }
        ]
    }
}
