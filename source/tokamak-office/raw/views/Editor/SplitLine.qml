// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// The handle between two sides of a SplitView: a one-pixel line that takes the pointer a few pixels either side.
Kirigami.Separator {
    id: line
    containmentMask: Item {
        x: line.width > line.height ? 0 : -4
        y: line.width > line.height ? -4 : 0
        width: line.width > line.height ? line.width : 9
        height: line.width > line.height ? 9 : line.height
    }
}
