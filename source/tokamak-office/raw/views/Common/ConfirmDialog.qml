// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// A question before a step that is not easily taken back. Cancel is the
// highlighted answer, so Enter never takes the step.
QuestionDialog {
    id: root

    property string confirmText
    property string confirmIcon: "dialog-ok"

    signal confirmed()

    parent: Overlay.overlay
    dialogType: Kirigami.PromptDialog.Warning
    lead: cancelAction

    customFooterActions: [
        Kirigami.Action {
            text: root.confirmText
            icon.name: root.confirmIcon
            onTriggered: { root.close(); root.confirmed() }
        },
        Kirigami.Action {
            id: cancelAction
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
