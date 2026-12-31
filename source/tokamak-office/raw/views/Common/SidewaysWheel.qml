// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// The wheel over a strip of tabs: down or right goes on to the last one.
Kirigami.WheelHandler {
    id: root

    onWheel: (event) => {
        const strip = root.target
        const turn = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
        const pixels = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.pixelDelta.x
        const by = pixels !== 0 ? pixels : turn / 120 * Kirigami.Units.gridUnit * 3
        const least = strip.originX, most = Math.max(least, least + strip.contentWidth - strip.width)
        strip.contentX = Math.max(least, Math.min(most, strip.contentX - by))
        event.accepted = true
    }
}
