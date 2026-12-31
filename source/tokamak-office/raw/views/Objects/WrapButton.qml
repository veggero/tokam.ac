// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How a text runs around an object, and what the object is held to.
Office.CommandMenuButton {
    command: "WrapOn"
    iconName: "text-wrap"
    label: i18nc("@action:button how text runs around a picture", "Wrap")
    labelled: true
    popup: Office.CommandMenu {
        commands: ["WrapOff", "WrapIdeal", "WrapOn", "WrapLeft", "WrapRight", "WrapThrough", "", "WrapContour", "WrapAnchorOnly", "",
            "SetAnchorToPage", "SetAnchorToPara", "SetAnchorAtChar", "SetAnchorToChar"]
    }
}
