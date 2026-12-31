// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// A dialog filled in and then taken with `lead`, the highlighted button of its `customFooterActions`: Return is its
// from anywhere in the form.
Kirigami.Dialog {
    id: root

    required property Kirigami.Action lead

    parent: Overlay.overlay
    padding: Kirigami.Units.largeSpacing
    standardButtons: Kirigami.Dialog.NoButton

    function take() { if (root.lead.enabled) root.lead.trigger() }
    Component.onCompleted: {
        root.contentItem.Keys.returnPressed.connect(root.take)
        root.contentItem.Keys.enterPressed.connect(root.take)
    }
    // The keys start at the first thing in the form.
    onOpened: root.contentItem.nextItemInFocusChain(true)?.forceActiveFocus(Qt.PopupFocusReason)
    onAboutToShow: {
        const button = root.customFooterButton(root.lead)
        if (button) button.highlighted = true
    }
}
