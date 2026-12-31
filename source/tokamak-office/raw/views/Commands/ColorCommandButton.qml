// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A command that sets a colour: a click gives the last one picked, which its
// icon wears; the arrow opens the colours.
Office.CommandMenuButton {
    id: root

    // What no colour is called: "Automatic", "None".
    property string noneText: i18nc("no color of one's own", "Automatic")
    property string lastColor: "#e5484d"
    // The name of its argument, when it is not the command's own.
    property string argument: root.command + ".Color"
    // The colour of what is selected, as "#rrggbb", or "".
    readonly property string current: {
        const value = parseInt(root.status.value)
        return isNaN(value) || value < 0 ? "" : "#" + value.toString(16).padStart(6, "0")
    }

    split: true
    function give(color, theme) {
        const values = {}
        values[root.argument] = { type: "long", value: color === "" ? -1 : parseInt(color.slice(1), 16) }
        if (theme) values[root.command + ".ComplexColorJSON"] = { type: "string", value: JSON.stringify(theme) }
        root.status.trigger(values)
    }
    run: () => root.give(root.lastColor)

    Rectangle {
        parent: root.button
        width: Math.round(root.button.icon.width * 0.9)
        height: 3
        radius: 1
        x: Math.round((parent.width - width) / 2)
        y: Math.round(parent.height / 2 + root.button.icon.height / 2 - 2)
        color: root.lastColor
        opacity: root.button.enabled ? 1 : 0.4
        z: 1
    }

    popup: Office.ColorPalette {
        noneText: root.noneText
        current: root.current
        onPicked: (color, theme) => {
            if (color !== "") root.lastColor = color
            root.give(color, theme)
        }
    }
}
