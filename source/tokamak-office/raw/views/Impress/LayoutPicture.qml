// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// What a layout of SlideLayouts looks like, small.
Item {
    id: picture

    property var layout: ({ boxes: [] })
    property bool current: false

    Repeater {
        model: picture.layout?.boxes ?? []
        Rectangle {
            required property var modelData
            x: Math.round(modelData[1] / 100 * picture.width)
            y: Math.round(modelData[2] / 100 * picture.height)
            width: Math.round(modelData[3] / 100 * picture.width)
            height: Math.round(modelData[4] / 100 * picture.height)
            radius: 2
            color: picture.current ? Qt.alpha(Kirigami.Theme.highlightColor, 0.55) : Qt.alpha(Kirigami.Theme.textColor, 0.22)
        }
    }
}
