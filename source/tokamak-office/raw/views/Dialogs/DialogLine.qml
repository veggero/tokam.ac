// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

Kirigami.Separator {
    required property Office.DialogControl control
    readonly property bool upright: control.values.orientation === "vertical"
    readonly property bool fills: !upright
    implicitWidth: 1
    implicitHeight: upright ? Kirigami.Units.gridUnit : 1
}
