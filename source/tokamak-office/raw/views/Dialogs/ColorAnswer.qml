// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The colour whatever of LibreOffice's wants one of any kind asks for: "Pick" in a dialog, "Custom Color…" in a list of colours.
Office.ColorWindow {
    id: root

    required property Office.DialogModel dialogs
    property string question

    onAccepted: root.dialogs.answerColor(root.question, root.color)
    onRejected: root.dialogs.answerColor(root.question, "")

    Connections {
        target: root.dialogs
        function onColorAsked(question, color) {
            if (root.question !== question) root.answer(false)
            root.question = question
            root.ask(color)
        }
    }
}
