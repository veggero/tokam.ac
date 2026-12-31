// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// What can be done to a document's styles: the menu of one, and the name asked for a new one.
Item {
    id: root

    required property string family
    // [{ name, text, own }]
    required property var styles
    readonly property Office.OfficeDocument document: Office.Editing.document
    signal changed()

    function change(what, name) {
        root.document.call("styles." + what, { family: root.family, name: name }, () => root.changed())
        Office.Editing.view.forceActiveFocus()
    }
    function openFor(style) { actions.style = style; actions.load().popup() }
    function askNew() { naming.load().open() }

    Office.MenuLoader {
        id: actions
        property var style: ({})
        sourceComponent: Menu {
            MenuItem { text: i18nc("@action:inmenu a style", "Apply"); icon.name: "dialog-ok-apply"; onTriggered: root.change("apply", actions.style.name) }
            MenuSeparator {}
            MenuItem { text: i18nc("@action:inmenu a style", "Edit Style…"); icon.name: "document-edit"; onTriggered: root.change("edit", actions.style.name) }
            MenuItem { text: i18nc("@action:inmenu a style takes the look of what is selected", "Update from Selection"); icon.name: "view-refresh"; onTriggered: root.change("update", actions.style.name) }
            MenuItem { text: i18nc("@action:inmenu a style", "New Style from Selection…"); icon.name: "list-add"; onTriggered: root.askNew() }
            MenuItem { text: i18nc("@action:inmenu a style", "Delete Style"); icon.name: "edit-delete"; enabled: actions.style.own ?? false; onTriggered: root.change("remove", actions.style.name) }
        }
    }

    Office.DialogLoader {
        id: naming
        host: root
        sourceComponent: Office.SaveNameDialog {
            readonly property var taken: typed => root.styles.some(style => style.text === typed.trim())
            title: i18nc("@title:window", "New Style")
            name: i18nc("the name a new style starts with", "New Style")
            store: ({ nameFor: typed => taken(typed) ? "" : typed.trim(), contains: taken })
            replacesText: i18n("There is a style of this name")
            onChosen: (name) => root.change("add", name)
        }
    }
}
