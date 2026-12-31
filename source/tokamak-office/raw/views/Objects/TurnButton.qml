// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Turns and flips the objects selected.
Office.CommandMenuButton {
    id: button

    command: "RotateRight"
    label: i18nc("@action:button", "Rotate")
    labelled: true
    popup: Office.CommandMenu {
        commands: [{ command: "RotateLeft", label: i18nc("@action:inmenu", "Rotate Left") }, { command: "RotateRight", label: i18nc("@action:inmenu", "Rotate Right") }, "", "FlipHorizontal", "FlipVertical"]
    }
}
