// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes

// A line of Office.BorderPen.styles.
Item {
    id: root

    required property var line
    property color color
    implicitHeight: 6

    component Stroke: ShapePath {
        required property real at
        strokeColor: root.color
        fillColor: "transparent"
        strokeWidth: root.line.style === 3 ? 1 : Math.max(1, Math.round(root.line.width / 28))
        capStyle: ShapePath.FlatCap
        strokeStyle: [1, 2, 14, 16].includes(root.line.style) ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: ({ 1: [1, 2], 2: [6, 3], 14: [3, 1.5], 16: [6, 2, 1, 2] })[root.line.style] ?? [4, 2]
        startX: 2
        startY: at
        PathLine { x: root.width - 2; y: at }
    }
    Shape {
        anchors.fill: parent
        readonly property real middle: Math.round(root.height / 2) + 0.5
        Stroke { at: Math.round(root.height / 2) + (root.line.style === 3 ? -1.5 : root.line.width > 40 && root.line.width < 70 ? 0 : 0.5) }
        Stroke { at: Math.round(root.height / 2) + 1.5; strokeColor: root.line.style === 3 ? root.color : "transparent" }
    }
}
