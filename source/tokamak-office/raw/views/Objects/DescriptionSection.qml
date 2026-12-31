// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What the object selected is, in words, for people who do not see it.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property var now: section.look.now
    title: i18nc("@title:group what an object is, in words", "Description")
    name: "object.description"
    expanded: false

    // Written in the document when it is left.
    function write(name, text, title) { if (text !== (section.now[name] ?? "")) section.look.set({ [name]: text }, title) }

    component Line: TextField {
        id: line
        required property string name
        required property string title
        text: section.now[name] ?? ""
        Layout.fillWidth: true
        Accessible.name: title
        onEditingFinished: section.write(name, text, title)
        // Typing breaks the binding.
        Connections { target: section.look; function onNowChanged() { if (!line.activeFocus) line.text = section.now[line.name] ?? "" } }
    }
    Office.SettingRow { label: i18nc("@label:textbox of an object", "Name"); Line { name: "Name"; title: i18nc("@action:undo", "Name") } }
    Office.SettingRow { label: i18nc("@label:textbox of an object", "Title"); Line { name: "Title"; title: i18nc("@action:undo", "Title") } }
    ScrollView {
        Layout.fillWidth: true
        implicitHeight: Kirigami.Units.gridUnit * 5
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        TextArea {
            id: words
            wrapMode: TextEdit.Wrap
            text: section.now.Description ?? ""
            placeholderText: i18nc("@info:placeholder", "What it shows, for people who do not see it")
            Accessible.name: i18nc("@label:textbox", "Description")
            KeyNavigation.priority: KeyNavigation.BeforeItem
            KeyNavigation.tab: decorative
            onActiveFocusChanged: if (!activeFocus) section.write("Description", text, i18nc("@action:undo", "Description"))
            Connections { target: section.look; function onNowChanged() { if (!words.activeFocus) words.text = section.now.Description ?? "" } }
        }
    }
    Office.ObjectSwitch { id: decorative; visible: section.now.Decorative !== undefined; look: section.look; name: "Decorative"; text: i18nc("@option:check an object that says nothing", "Only decoration") }
}
