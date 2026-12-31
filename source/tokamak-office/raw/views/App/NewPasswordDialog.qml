// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The password the document is saved with from now on.
Office.QuestionDialog {
    id: root

    required property Office.OfficeDocument document
    readonly property bool matches: first.text !== "" && first.text === second.text

    function set(password) {
        root.close()
        root.document.setPassword(password)
    }
    onAboutToShow: { first.clear(); second.clear() }
    onOpened: first.forceActiveFocus()

    parent: Overlay.overlay
    lead: setAction
    preferredWidth: Kirigami.Units.gridUnit * 22
    title: root.document.encrypted ? i18n("Change the password of “%1”", root.document.name) : i18n("Protect “%1” with a password", root.document.name)

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Label {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            text: i18n("It is asked every time the document is opened. Nobody can open it without, so keep the password somewhere safe.")
            wrapMode: Text.Wrap
        }
        Kirigami.PasswordField {
            id: first
            Layout.fillWidth: true
            placeholderText: i18n("New password")
            // Past the button that shows it.
            KeyNavigation.tab: second
            onAccepted: second.forceActiveFocus()
        }
        Kirigami.PasswordField {
            id: second
            Layout.fillWidth: true
            placeholderText: i18n("The same again")
            onAccepted: if (root.matches) root.set(first.text)
        }
        Label {
            opacity: second.text !== "" && !root.matches ? 1 : 0
            text: i18n("The two are not the same.")
            color: Kirigami.Theme.negativeTextColor
        }
    }

    customFooterActions: [
        Kirigami.Action {
            id: setAction
            text: i18n("Set Password")
            icon.name: "document-encrypt"
            enabled: root.matches
            onTriggered: root.set(first.text)
        },
        Kirigami.Action {
            visible: root.document.encrypted
            text: i18n("Remove Password")
            icon.name: "document-decrypt"
            onTriggered: root.set("")
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
