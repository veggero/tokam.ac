// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

ProgressBar {
    required property Office.DialogControl control
    from: 0
    to: 100
    value: Number(control.values.value ?? 0)
    Accessible.name: control.label
}
