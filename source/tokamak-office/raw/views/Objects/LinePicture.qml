// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// A line as it is dashed, and what it ends with: entries of ObjectPresets, or null.
Shape {
    id: root

    property var dash: null
    property var end: null
    property real thickness: 2
    readonly property color ink: Kirigami.Theme.textColor
    implicitWidth: Kirigami.Units.gridUnit * 5
    implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.2)
    preferredRendererType: Shape.CurveRenderer

    // The end lies on its side, its tip at the right.
    readonly property real tall: root.height * 0.8
    readonly property var drawn: {
        if (!root.end) return { path: "", long: 0 }
        // Its own box says only what it is a multiple of: some are drawn far out of it.
        const numbers = root.end.box
        const scale = Math.min(root.tall / numbers[2], root.width * 0.55 / Math.max(numbers[3], 1))
        return { path: root.end.path, scale: scale, long: numbers[3] * scale, box: numbers }
    }

    ShapePath {
        strokeColor: root.ink
        strokeWidth: root.thickness
        fillColor: "transparent"
        capStyle: root.dash?.round ? ShapePath.RoundCap : ShapePath.FlatCap
        strokeStyle: root.dash ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: {
            if (!root.dash) return [1, 0]
            const pattern = [root.dash.dash, root.dash.gap]
            for (let i = 0; i < root.dash.dots; ++i) pattern.push(root.dash.round ? 0.01 : 1, root.dash.gap)
            return pattern
        }
        // Both ends at once: set one by one they were at times left at different heights.
        PathPolyline {
            // Not through an end one can see through.
            readonly property real until: root.width - (!root.end ? root.thickness : /unfilled/.test(root.end.name) ? root.drawn.long : /^(CF|Line|Dim)/.test(root.end.name) ? 2 : root.drawn.long * 0.6)
            path: [Qt.point(root.thickness, root.height / 2), Qt.point(until, root.height / 2)]
        }
    }
    Shape {
        visible: !!root.end
        preferredRendererType: Shape.CurveRenderer
        transform: [
            Translate { x: -(root.drawn.box?.[0] ?? 0) - (root.drawn.box?.[2] ?? 0) / 2; y: -(root.drawn.box?.[1] ?? 0) },
            Scale { xScale: root.drawn.scale ?? 1; yScale: root.drawn.scale ?? 1 },
            Rotation { angle: 90 },
            Translate { x: root.width - 1; y: root.height / 2 }
        ]
        ShapePath {
            strokeWidth: -1
            fillColor: root.ink
            PathSvg { path: root.drawn.path }
        }
    }
}
