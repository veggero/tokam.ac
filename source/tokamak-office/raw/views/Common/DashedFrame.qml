// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// A rounded frame drawn dashed: the outline of somewhere something can go -
// a link not made yet, an effect not added yet.
Shape {
    id: root

    property color strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.28)
    property color fillColor: "transparent"
    property real radius: Kirigami.Units.cornerRadius
    property real strokeWidth: 1
    property real inset: 0.5
    property var dashPattern: [3, 3]

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: root.strokeColor
        fillColor: root.fillColor
        strokeWidth: root.strokeWidth
        strokeStyle: ShapePath.DashLine
        dashPattern: root.dashPattern
        PathRectangle {
            x: root.inset
            y: root.inset
            width: Math.max(0, root.width - root.inset * 2)
            height: Math.max(0, root.height - root.inset * 2)
            radius: root.radius
        }
    }
}
