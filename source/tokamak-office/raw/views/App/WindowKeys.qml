// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The keys the window answers to whatever has the focus in it: one Shortcut
// for each of its actions that has a key in the Keymap.
Item {
    id: keys

    required property DocumentActions actions
    // The welcome screen covers the document: its keys are the screen's, but Settings, full screen and Quit.
    property bool covered: false
    signal findRequested()
    signal menuRequested()

    Instantiator {
        model: keys.actions.all.filter(a => a.key !== "")
        Shortcut {
            required property AppAction modelData
            sequences: Office.Keymap.keys(modelData.key)
            enabled: modelData.enabled && (!keys.covered || modelData.key.startsWith("app."))
            onActivated: modelData.trigger()
        }
    }
    Shortcut {
        sequences: Office.Keymap.keys("command.find")
        enabled: !keys.covered && keys.actions.ready
        onActivated: keys.findRequested()
    }
    Shortcut {
        sequences: Office.Keymap.keys("document.menu")
        enabled: !keys.covered && !!keys.actions.page
        onActivated: keys.menuRequested()
    }
}
