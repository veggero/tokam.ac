// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Asks the password a document opens with, again when it was not that one.
Kirigami.PromptDialog {
    id: root

    required property Office.OfficeDocument document
    // Known only to change it: without, the document opens to be read.
    property bool onlyToModify: false
    property int asked: 0
    // Not opened, and so of no use.
    signal refused()

    function ask(onlyToModify) {
        root.onlyToModify = onlyToModify
        root.asked += 1
        root.answered = false
        field.clear()
        root.open()
    }
    property bool answered: false
    function answer() {
        if (field.text === "") return
        root.answered = true
        root.close()
        root.document.givePassword(field.text)
    }
    onClosed: {
        if (root.answered) return
        root.document.refusePassword()
        if (!root.onlyToModify) root.refused()
    }

    parent: Overlay.overlay
    dialogType: Kirigami.PromptDialog.None
    preferredWidth: Kirigami.Units.gridUnit * 22
    title: i18n("“%1” is protected", root.document.name)
    onOpened: field.forceActiveFocus()

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Label {
            Layout.fillWidth: true
            text: root.onlyToModify ? i18n("Enter its password to change it, or open it to read.") : i18n("Enter its password to open it.")
            wrapMode: Text.Wrap
        }
        Kirigami.PasswordField {
            id: field
            objectName: "documentPassword"
            Layout.fillWidth: true
            onAccepted: root.answer()
        }
        Label {
            visible: root.asked > 1
            text: i18n("That was not its password.")
            color: Kirigami.Theme.negativeTextColor
        }
    }

    standardButtons: Kirigami.Dialog.NoButton
    customFooterActions: [
        Kirigami.Action {
            text: i18n("Open")
            icon.name: "document-open"
            enabled: field.text !== ""
            onTriggered: root.answer()
        },
        Kirigami.Action {
            text: root.onlyToModify ? i18n("Open Read-Only") : i18n("Cancel")
            icon.name: root.onlyToModify ? "document-preview" : "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
