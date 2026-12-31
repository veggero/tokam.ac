// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The rest: what is done to a text now and then.
Office.CommandRow {
    Office.CommandButton { command: "OnlineAutoFormat"; labelled: true; label: i18n("Correct While Typing") }
    Office.CommandButton { command: "AutoFormatApply"; labelled: true; label: i18nc("@action:button correct the whole text", "Correct Now") }
    Office.CommandButton { command: "AutoCorrectDlg"; icon.name: "autocorrection"; labelled: true; label: i18nc("@action:button what is corrected while typing", "Corrections") }
    Office.CommandButton { command: "EditGlossary"; labelled: true; label: i18n("AutoText") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "SortDialog"; labelled: true; label: i18n("Sort") }
    Office.CommandButton { command: "Calculate"; labelled: true; label: i18n("Calculate") }
    Office.CommandMenuButton {
        command: "TextToTable"
        labelled: true
        label: i18nc("@action:button between text and tables", "Convert")
        popup: Office.CommandMenu { commands: [{ command: "ConvertTableText", label: i18nc("@action:inmenu text to a table, or a table to text", "Text to Table or Back…") }] }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "UpdateAll"; icon.name: "view-refresh"; labelled: true; label: i18nc("@action:button fields, indexes, links", "Update Everything") }
    Office.CommandButton { command: "GotoPage"; icon.name: "go-jump"; labelled: true; label: i18n("Go to Page") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "RunMacro"; icon.name: "system-run"; labelled: true; label: i18n("Run Macro") }
}
