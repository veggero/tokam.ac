// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Looks like a combo box and opens something richer than a list: give it a `popup`.
Office.OptionsCombo {
    id: field

    property string text
    options: [field.text]
    storedIndex: 0
}
