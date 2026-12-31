// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// A question answered by the buttons of `customFooterActions`, at the width
// every question here has. `lead` is the answer drawn highlighted: the one
// to take when unsure, never the step that is not easily taken back.
Kirigami.PromptDialog {
    id: root

    property Kirigami.Action lead: null

    preferredWidth: Kirigami.Units.gridUnit * 26
    maximumWidth: preferredWidth
    standardButtons: Kirigami.Dialog.NoButton

    // The footer's buttons are made with the dialog, so they are there by the time it opens.
    onAboutToShow: {
        const button = root.lead ? root.customFooterButton(root.lead) : null
        if (button) button.highlighted = true
    }
    // Return is its, or of the button the cursor is on, on desktops where only the space bar presses one too.
    onOpened: {
        for (const action of root.customFooterActions) {
            const keys = root.customFooterButton(action)?.Keys
            keys?.returnPressed.connect(() => action.trigger())
            keys?.enterPressed.connect(() => action.trigger())
        }
        if (root.lead) root.customFooterButton(root.lead)?.forceActiveFocus(Qt.PopupFocusReason)
    }
}
