// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Office as Office

// A number of the objects selected: LibreOffice's property `name`, or a `part` of it.
Office.DraggableValueBox {
    id: field

    required property Office.ObjectLook look
    required property string name
    property string part
    // What its step of Undo is called.
    property string title
    // In 1/100 mm, shown in the units of the settings.
    property bool length: false
    property string unit
    property int decimals: 0
    property real step: 1
    // How many of LibreOffice's make one shown.
    property real per: 1
    // Bounds, in LibreOffice's.
    property real least: NaN
    property real most: NaN

    readonly property var stored: {
        const value = field.look.now[field.name]
        return field.part && value ? value[field.part] : value
    }
    readonly property real one: field.length ? Office.Units.hundredths : field.per
    Layout.fillWidth: true
    implicitHeight: Office.SettingStyle.fieldHeight
    format: field.length ? ({ unit: Office.Units.name, decimals: Office.Units.decimals, step: Office.Units.step }) : ({ unit: field.unit, decimals: field.decimals, step: field.step })
    from: field.least / field.one
    to: field.most / field.one
    mixed: field.stored === null
    value: (field.stored ?? 0) / field.one
    ToolTip.text: field.title
    onDraggingChanged: field.look.dragging = field.dragging
    onValueEdited: (value) => {
        const given = Math.round(value * field.one), values = {}
        values[field.name] = field.part ? {} : given
        if (field.part) values[field.name][field.part] = given
        field.look.set(values, field.title)
    }
}
