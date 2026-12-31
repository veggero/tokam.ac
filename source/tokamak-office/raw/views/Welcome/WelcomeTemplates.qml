// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Everything a new document can start from, by kind: the application's own
// templates, the user's, and LibreOffice's.
WelcomePageFrame {
    id: root

    // What is searched for, or "", and the only kind wanted, or None.
    property string query: ""
    property int kind: Office.OfficeDocument.None
    // Up from the first of them.
    property var above: () => false
    signal templateRequested(url file, string name)
    signal editRequested(url file)

    readonly property var groups: {
        const groups = []
        for (const t of Office.Templates.all) {
            if (root.kind !== Office.OfficeDocument.None && t.kind !== root.kind) continue
            if (!(t.name + " " + t.group + " " + Office.FileFormats.typeName(t.kind)).toLowerCase().includes(root.query)) continue
            const group = groups.find(g => g.name === t.group)
            if (group) group.templates.push(t)
            else groups.push({ name: t.group, templates: [t] })
        }
        return groups
    }

    function focusStart() { sections.itemAt(0)?.cards.focusFirst() }

    Repeater {
        id: sections
        model: root.groups
        ColumnLayout {
            id: group
            required property var modelData
            required property int index
            readonly property alias cards: cards
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.ListSectionHeader {
                leftPadding: 0
                Layout.fillWidth: true
                text: group.modelData.name
            }
            WelcomeCards {
                id: cards
                Layout.fillWidth: true
                above: () => group.index > 0 ? sections.itemAt(group.index - 1).cards.focusFirst() : root.above()
                below: () => sections.itemAt(group.index + 1)?.cards.focusFirst()
                model: group.modelData.templates
                delegate: WelcomeCard {
                    id: card
                    required property var modelData
                    objectName: "template"
                    Layout.fillWidth: true
                    name: modelData.name
                    line: Office.FileFormats.typeName(modelData.kind)
                    kind: modelData.kind
                    file: modelData.file
                    onClicked: root.templateRequested(modelData.file, modelData.name)
                    onMenuRequested: (byPointer) => {
                        if (!modelData.own) return
                        menu.template = modelData
                        if (byPointer) menu.popup()
                        else menu.popup(card, 0, card.height)
                    }
                    Keys.onDeletePressed: if (modelData.own) removeDialog.ask(modelData)
                }
            }
        }
    }

    Kirigami.PlaceholderMessage {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.gridUnit * 3
        visible: root.groups.length === 0
        icon.name: root.query === "" ? "document-new-from-template" : "search"
        text: root.query === "" ? i18n("No templates of this kind") : i18n("No template matches “%1”", root.query)
    }

    Menu {
        id: menu
        property var template: null
        MenuItem {
            text: i18n("Rename…")
            icon.name: "edit-rename"
            onTriggered: renameDialog.ask(menu.template)
        }
        MenuItem {
            text: i18n("Edit Template")
            icon.name: "document-edit"
            onTriggered: root.editRequested(menu.template.file)
        }
        MenuItem {
            text: i18n("Remove…")
            icon.name: "edit-delete"
            onTriggered: removeDialog.ask(menu.template)
        }
    }
    Office.SaveNameDialog {
        id: renameDialog
        property var template: null
        function ask(template) { renameDialog.template = template; renameDialog.name = template.name; renameDialog.open() }
        store: QtObject {
            function nameFor(typed) { return Office.Templates.nameFor(typed) }
            function contains(typed) { return typed.trim() !== renameDialog.template?.name && Office.Templates.contains(typed) }
        }
        title: i18n("Rename the template “%1”", renameDialog.template?.name ?? "")
        replaces: false
        replacesText: i18n("There is a template of that name already.")
        confirmText: i18n("Rename")
        confirmIcon: "edit-rename"
        onChosen: (name) => Office.Templates.rename(renameDialog.template.file, name)
    }
    Office.ConfirmDialog {
        id: removeDialog
        objectName: "removeTemplateDialog"
        property var template: null
        function ask(template) { removeDialog.template = template; removeDialog.open() }
        title: i18n("Remove the template “%1”?", removeDialog.template?.name ?? "")
        subtitle: i18n("Documents made from it are not affected.")
        confirmText: i18n("Remove")
        confirmIcon: "edit-delete"
        onConfirmed: Office.Templates.remove(removeDialog.template.file)
    }
}
