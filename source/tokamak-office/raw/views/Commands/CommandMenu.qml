// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// A menu of commands by their names, "" for a line between:
//   popup: Office.CommandMenu { commands: ["BringToFront", "Forward", "", "Backward"] }
// An entry may also be { command, arguments, label, run }.
Menu {
    id: menu

    property var commands: []

    Component { id: entry; Office.CommandEntry {} }
    Component { id: line; MenuSeparator {} }
    Component.onCompleted: {
        for (const command of menu.commands) {
            if (command === "") menu.addItem(line.createObject(menu.contentItem))
            else menu.addItem(entry.createObject(menu.contentItem, typeof command === "string" ? { command: command } : command))
        }
    }
}
