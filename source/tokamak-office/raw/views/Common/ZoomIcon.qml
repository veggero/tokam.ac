// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// An icon that stays sharp inside a scaled item: it is rasterized `zoom` times
// its size and shrunk back to the size it is given, so the scale it is drawn
// at is no bigger than the bitmap behind it. `zoom` is a step the owner of the
// scale picks, so a pinch redraws the icon a few times and not every frame.
Item {
    id: root

    property alias source: icon.source
    property alias color: icon.color
    property alias isMask: icon.isMask
    property real zoom: 1

    Kirigami.Icon {
        id: icon
        width: Math.max(1, Math.ceil(root.width * root.zoom))
        height: Math.max(1, Math.ceil(root.height * root.zoom))
        scale: root.width > 0 ? root.width / icon.width : 1
        transformOrigin: Item.TopLeft
    }
}
