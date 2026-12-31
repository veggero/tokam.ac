// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Asks the name to keep something under in the user's own folder (a template,
// a preset), saying when it replaces one of that name. What the dialog says
// about it goes above the name.
QuestionDialog {
    id: root

    // UserTemplates or UserPresets: nameFor() and contains() of a typed name.
    required property var store
    property alias name: nameField.text
    property alias nameField: nameField
    property string replacesText
    // What its button does, which a replacement may keep from doing it.
    property string confirmText: i18n("Save")
    property string confirmIcon: "document-save"
    property bool replaces: true
    readonly property bool taken: root.store.contains(nameField.text)
    // Whether there is anything to save besides the name.
    property bool ready: true
    // Whether the name was typed since the dialog opened, rather than given.
    property bool typed: false
    default property alias content: above.data

    signal chosen(string name)

    parent: Overlay.overlay
    preferredWidth: Kirigami.Units.gridUnit * 22
    lead: saveAction
    onAboutToShow: root.typed = false
    onOpened: { nameField.selectAll(); nameField.forceActiveFocus() }

    function save() {
        const name = root.store.nameFor(nameField.text)
        if (name === "" || !root.ready || root.taken && !root.replaces) return
        root.close()
        root.chosen(name)
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        ColumnLayout {
            id: above
            spacing: Kirigami.Units.smallSpacing
            visible: children.length > 0
            Layout.bottomMargin: Kirigami.Units.smallSpacing
        }
        TextField {
            id: nameField
            Layout.fillWidth: true
            onTextEdited: root.typed = true
            onAccepted: root.save()
        }
        Label {
            visible: root.taken
            text: root.replacesText
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
        }
    }

    customFooterActions: [
        Kirigami.Action {
            id: saveAction
            text: root.confirmText
            icon.name: root.confirmIcon
            enabled: root.store.nameFor(nameField.text) !== "" && root.ready && !(root.taken && !root.replaces)
            onTriggered: root.save()
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
