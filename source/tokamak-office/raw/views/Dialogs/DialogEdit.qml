// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A line of text of a dialog.
TextField {
    id: root

    required property Office.DialogControl control
    readonly property real widest: Kirigami.Units.gridUnit * 30

    implicitWidth: Kirigami.Units.gridUnit * 11
    text: root.control.text
    placeholderText: root.control.values.placeholder ?? ""
    echoMode: root.control.values.password ? TextInput.Password : TextInput.Normal
    Accessible.name: root.control.label
    Accessible.description: root.control.tip
    onTextEdited: root.control.write(root.text)
    onEditingFinished: root.control.finish()
    onActiveFocusChanged: if (root.activeFocus) root.control.focused()
    Keys.onReturnPressed: (event) => { root.control.send("activate"); event.accepted = false }
    Keys.onEnterPressed: (event) => { root.control.send("activate"); event.accepted = false }
    Connections {
        target: root.control
        function onSelectionWanted(start, end) { root.select(start, end) }
    }
}
