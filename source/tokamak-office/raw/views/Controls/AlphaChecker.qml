// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// The grey chequerboard under anything showing a colour that might not be opaque.
Canvas {

    property int cell: 6

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        let ctx = getContext("2d")
        ctx.fillStyle = "#ffffff"
        ctx.fillRect(0, 0, width, height)
        ctx.fillStyle = "#c8c8c8"
        for (let y = 0, row = 0; y < height; y += cell, ++row)
            for (let x = row % 2 ? cell : 0; x < width; x += cell * 2) ctx.fillRect(x, y, cell, cell)
    }
}
