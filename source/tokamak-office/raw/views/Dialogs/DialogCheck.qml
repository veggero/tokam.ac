// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A yes or no of a dialog.
CheckBox {
    id: root

    required property Office.DialogControl control
    readonly property bool leads: true
    text: root.control.text.replace(/:\s*$/, "")
    tristate: root.control.values.checked === "indeterminate"
    Accessible.name: root.control.label
    Accessible.description: root.control.tip
    Office.TickFollows {
        button: root
        on: root.control.checked
        onAsked: (wanted) => root.control.setChecked(wanted)
    }
}
