// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// A RowReorder row's place while another is dragged past it: slid aside,
// gliding there, but not the row in the hand nor rows settling after a drop.
Translate {
    id: shift
    required property RowReorder reorder
    required property int index
    y: shift.reorder.dyOf(shift.index)
    Behavior on y {
        enabled: !shift.reorder.settling && shift.index !== shift.reorder.dragIndex
        NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
    }
}
