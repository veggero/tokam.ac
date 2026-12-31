// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// A length in 1/100 mm, written in the units of the application's settings.
Office.DraggableValueBox {
    id: field

    property real length: 0
    signal lengthEdited(real length)

    format: ({ unit: Office.Units.name, decimals: Office.Units.decimals, step: Office.Units.step })
    // "2.5", not "2.50".
    textOf: (value) => Office.SettingRows.formatNumber(value, field.format).replace(/([.,]\d*?)0+$/, "$1").replace(/[.,]$/, "")
    value: field.length / Office.Units.hundredths
    onValueEdited: (value) => field.lengthEdited(Math.round(value * Office.Units.hundredths))
}
