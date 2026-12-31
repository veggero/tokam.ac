// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// One of a few of what LibreOffice's property `name` of the objects selected can be.
Office.OptionsCombo {
    id: field

    required property Office.ObjectLook look
    required property string name
    property string part
    property string title
    // [[LibreOffice's word, ours]…]
    required property var choices

    readonly property var stored: {
        const value = field.look.now[field.name]
        return field.part && value ? value[field.part] : value
    }
    options: field.choices.map(choice => choice[1])
    storedIndex: field.choices.findIndex(choice => choice[0] === field.stored)
    detail: field.stored === null ? i18nc("@info several values that differ", "Mixed") : ""
    Accessible.name: field.title
    onActivated: (index) => {
        const values = {}
        values[field.name] = field.choices[index][0]
        if (field.part) values[field.name] = { [field.part]: field.choices[index][0] }
        field.look.set(values, field.title)
    }
}
