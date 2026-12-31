// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// A colour of the objects selected: LibreOffice's property `name`, or a `part` of it.
Office.ColorBox {
    id: field

    required property Office.ObjectLook look
    required property string property
    property string part
    property string title
    // The command that keeps a colour of the theme as the theme's.
    property string command

    readonly property var stored: {
        const value = field.look.now[field.property]
        return field.part && value ? value[field.part] : value
    }
    Layout.fillWidth: true
    name: field.title
    color: field.stored ?? 0
    mixed: field.stored === null
    onPicked: (color, theme) => {
        if (theme && field.command && field.look.script === "objects") {
            const values = {}
            values[field.command + ".Color"] = { type: "long", value: color }
            values[field.command + ".ComplexColorJSON"] = { type: "string", value: JSON.stringify(theme) }
            return field.look.document.run(field.command, values)
        }
        field.look.set({ [field.property]: field.part ? { [field.part]: color } : color }, field.title)
    }
}
