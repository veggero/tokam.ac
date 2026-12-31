// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The key the Keymap has for `action`, while the editor it is in is the one on show.
Item {
    id: root

    property string action
    property bool repeats: false
    signal triggered()

    Shortcut {
        sequences: Office.Keymap.keys(root.action)
        enabled: root.visible && root.enabled
        autoRepeat: root.repeats
        onActivated: root.triggered()
    }
}
