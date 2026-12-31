// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// A corner or a side of a picture that is being cropped: dragged, it cuts instead of scaling.
Shape {
    id: root

    // As LibreOffice numbers them: from the top left, along the rows, the middle left out.
    required property int number
    readonly property int across: [1, 4, 6].includes(root.number) ? 1 : [3, 5, 8].includes(root.number) ? -1 : 0
    readonly property int down: root.number <= 3 ? 1 : root.number >= 6 ? -1 : 0
    readonly property int arm: 12
    // Along the edges, towards the middle of them.
    readonly property var line: root.across && root.down ? [Qt.point(root.across * root.arm, 0), Qt.point(0, 0), Qt.point(0, root.down * root.arm)]
        : root.down ? [Qt.point(-root.arm / 1.5, 0), Qt.point(root.arm / 1.5, 0)] : [Qt.point(0, -root.arm / 1.5), Qt.point(0, root.arm / 1.5)]

    component Line: ShapePath {
        fillColor: "transparent"
        joinStyle: ShapePath.MiterJoin
        capStyle: ShapePath.SquareCap
        PathPolyline { path: root.line }
    }
    Line { strokeColor: "white"; strokeWidth: 5 }
    Line { strokeColor: Kirigami.Theme.highlightColor; strokeWidth: 3 }
}
