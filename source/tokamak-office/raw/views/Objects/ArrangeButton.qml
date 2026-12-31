// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What is over what, and what goes together.
Office.CommandMenuButton {
    command: "BringToFront"
    label: i18nc("@action:button what is over what", "Order")
    labelled: true
    popup: Office.CommandMenu {
        id: menu
        commands: ["BringToFront", "ObjectForwardOne", "ObjectBackOne", "SendToBack", "", "FormatGroup",
            // LibreOffice does not say when there is none to take apart.
            { command: "FormatUngroup", enabled: Qt.binding(() => held.value === true) }, "EnterGroup", "LeaveGroup"]
        Office.OfficeQuery { id: held; document: Office.Editing.document; script: "objects.grouped"; active: menu.visible }
    }
}
