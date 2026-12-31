// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// A small table in the colors of a style: { head, odd, body }, "" for no fill.
Grid {
    id: picture

    property var style: ({})
    readonly property int across: 4
    columns: picture.across
    rows: 4
    spacing: 1
    Repeater {
        model: 16
        Rectangle {
            required property int index
            readonly property int row: Math.floor(index / picture.across)
            readonly property string fill: (row === 0 ? picture.style.head : row % 2 ? picture.style.odd : picture.style.body) ?? ""
            width: Math.floor((picture.width - 3) / picture.across)
            height: Math.floor((picture.height - 3) / 4)
            color: fill || "white"
            border.width: fill ? 0 : 1
            border.color: Qt.rgba(0, 0, 0, 0.25)
        }
    }
}
