// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Where a color, a bar or an icon begins: what it goes by, the number, and the color if there is one.
RowLayout {
    id: row

    // { type, value, color }
    required property var stop
    property var types: []
    signal edited(var stop)
    readonly property var choices: Office.RuleWords.stops.filter(one => row.types.includes(one.id))
    readonly property bool measured: !["least", "most", "auto"].includes(row.stop.type)
    function set(values) { row.edited(Object.assign({}, row.stop, values)) }

    spacing: Kirigami.Units.smallSpacing
    Office.OptionsCombo {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 7
        options: row.choices.map(one => one.text)
        storedIndex: row.choices.findIndex(one => one.id === row.stop.type)
        onActivated: (index) => row.set({ type: row.choices[index].id, value: row.stop.value === "" ? "0" : row.stop.value })
    }
    TextField {
        Layout.fillWidth: true
        opacity: row.measured ? 1 : 0
        enabled: row.measured
        text: row.stop.value
        Accessible.name: i18n("Value")
        onTextEdited: row.set({ value: text })
    }
    Office.ColorField {
        visible: row.stop.color !== undefined
        color: row.stop.color ?? ""
        onPicked: (color) => row.set({ color: color })
    }
}
