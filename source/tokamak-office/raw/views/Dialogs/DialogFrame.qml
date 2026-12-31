// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A named group of a dialog: its name, words or a tick, over what is in it.
ColumnLayout {
    id: root

    required property Office.DialogControl control
    readonly property Office.DialogControl heading: root.control.children.length > 1 ? root.control.children[0] : null
    readonly property bool words: root.heading?.type === "fixedtext"
    spacing: Office.SettingStyle.rowGap

    Kirigami.ListSectionHeader {
        visible: root.words && root.heading.visible && text !== ""
        text: root.words ? root.heading.plainText.replace(/[:\uff1a]\s*$/, "") : ""
        // What it is over starts where it does.
        Layout.leftMargin: -leftPadding
        Layout.fillWidth: true
    }
    Repeater {
        model: root.control.parts
        delegate: Office.DialogItem {
            required property Office.DialogControl part
            control: part
            visible: part.visible && !(root.words && part === root.heading)
        }
    }
}
