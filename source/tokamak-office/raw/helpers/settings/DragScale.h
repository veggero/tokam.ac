// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QtQml/qqml.h>

#include <algorithm>
#include <cmath>

// How far a drag-to-change field has been dragged: 1:1 near the press, faster past it (Shift: 1:1).
class DragScale : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // The pixels either side of the press that stay 1:1.
    static constexpr qreal kLinearZone = 24;
    // Pixels past that zone per extra 1x of speed.
    static constexpr qreal kRampLength = 100;
    // How much of the value itself one pixel is worth on a large value.
    static constexpr qreal kRelativeRate = 0.0025;

public:
    using QObject::QObject;

    // The distance `pixels` of drag stands for: odd, smooth and increasing.
    Q_INVOKABLE qreal accelerate(qreal pixels, int modifiers = 0) const {
        if (modifiers & Qt::ShiftModifier) return pixels;
        const qreal past = std::max(qreal(0), std::abs(pixels) - kLinearZone);
        return std::copysign(std::abs(pixels) + past * past / (2 * kRampLength), pixels);
    }

    // What one pixel is worth on a field reading `value`, `base` being the field's own step.
    Q_INVOKABLE qreal step(qreal value, qreal base, int modifiers = 0) const {
        if (modifiers & Qt::ShiftModifier) return base;
        return std::max(base, std::abs(value) * kRelativeRate);
    }
};
