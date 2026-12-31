// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How long something takes or waits.
Office.SettledValueBox {
    from: 0
    to: NaN
    format: ({ unit: i18nc("@label seconds", "s"), step: 0.1 })
}
