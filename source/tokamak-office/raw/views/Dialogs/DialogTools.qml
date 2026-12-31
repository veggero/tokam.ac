// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A row of small buttons of a dialog.
Row {
    id: root

    required property Office.DialogControl control
    spacing: 2

    Repeater {
        model: root.control.parts
        delegate: Loader {
            id: slot
            required property Office.DialogControl part
            visible: part.visible
            sourceComponent: part.type === "toolitem" ? tool : other
            Component {
                id: tool
                Office.TipToolButton {
                    readonly property string command: slot.part.values.command ?? ""
                    text: slot.part.plainText
                    enabled: slot.part.enabled
                    icon.name: Office.CommandIcons.of(command) || Office.DialogGlyphs.of(slot.part)
                    display: icon.name !== "" || slot.part.picture !== "" ? AbstractButton.IconOnly : AbstractButton.TextOnly
                    ToolTip.text: slot.part.values.tooltip || slot.part.plainText
                    checkable: slot.part.values.selected !== undefined
                    checked: slot.part.values.selected === true
                    onClicked: root.control.send(slot.part.values.dropdown ? "openmenu" : "click", slot.part.name || command)
                    Image { anchors.centerIn: parent; visible: parent.icon.name === "" && slot.part.picture !== ""; source: visible ? slot.part.picture : "" }
                }
            }
            Component { id: other; Office.DialogItem { control: slot.part } }
        }
    }
}
