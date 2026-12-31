// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

Image {
    required property Office.DialogControl control
    source: control.picture
    Accessible.role: Accessible.Graphic
    Accessible.name: control.label
}
