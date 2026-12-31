// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// A gradient as LibreOffice fills a shape of this size with it.
Canvas {
    id: root

    // { style, angle (degrees), border, x, y (shares), stops: [[at, color]…] }, as in ObjectPresets.
    property var gradient: null
    onGradientChanged: root.requestPaint()
    onWidthChanged: root.requestPaint()
    onHeightChanged: root.requestPaint()

    function colorAt(at) {
        const stops = root.gradient.stops
        const next = stops.findIndex(stop => stop[0] >= at)
        if (next < 0) return Qt.color(stops[stops.length - 1][1])
        if (next === 0) return Qt.color(stops[0][1])
        const [a, b] = [stops[next - 1], stops[next]], share = b[0] > a[0] ? (at - a[0]) / (b[0] - a[0]) : 1
        const from = Qt.color(a[1]), to = Qt.color(b[1])
        return Qt.rgba(from.r + (to.r - from.r) * share, from.g + (to.g - from.g) * share, from.b + (to.b - from.b) * share, 1)
    }
    onPaint: {
        const context = root.getContext("2d")
        context.reset()
        if (!root.gradient?.stops.length || width <= 0 || height <= 0) return
        const { style, border, x, y } = root.gradient, turned = -root.gradient.angle * Math.PI / 180
        const w = root.width, h = root.height
        context.beginPath()
        context.roundedRect(0, 0, w, h, 3, 3)
        context.clip()
        if (style === "linear" || style === "axial") {
            const dx = -Math.sin(turned), dy = Math.cos(turned), half = (Math.abs(w * dx) + Math.abs(h * dy)) / 2
            const fill = context.createLinearGradient(w / 2 - dx * half, h / 2 - dy * half, w / 2 + dx * half, h / 2 + dy * half)
            for (const [at, color] of root.gradient.stops) {
                const inside = border + at * (1 - border)
                if (style === "linear") fill.addColorStop(inside, color)
                else { fill.addColorStop(inside / 2, color); fill.addColorStop(1 - inside / 2, color) }
            }
            context.fillStyle = fill
            context.fillRect(0, 0, w, h)
            return
        }
        // From the outside in.
        context.fillStyle = root.colorAt(0)
        context.fillRect(0, 0, w, h)
        const round = style === "radial" || style === "ellipsoid", diagonal = Math.hypot(w, h) / 2, side = Math.max(w, h) / 2
        const across = style === "radial" ? diagonal : style === "ellipsoid" ? w * Math.SQRT1_2 : style === "square" ? side : w / 2
        const down = style === "radial" ? diagonal : style === "ellipsoid" ? h * Math.SQRT1_2 : style === "square" ? side : h / 2
        // Turned, a box has to be larger to reach the corners.
        const more = round ? 1 : (Math.abs(Math.cos(turned)) + Math.abs(Math.sin(turned)))
        context.translate(w * x, h * y)
        context.rotate(turned)
        const steps = 48
        for (let i = 0; i <= steps; ++i) {
            const share = (1 - i / steps) * (1 - border), a = across * more * share, b = down * more * share
            context.fillStyle = root.colorAt(i / steps)
            context.beginPath()
            if (round) context.ellipse(-a, -b, a * 2, b * 2)
            else context.rect(-a, -b, a * 2, b * 2)
            context.fill()
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: 3
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
    }
}
