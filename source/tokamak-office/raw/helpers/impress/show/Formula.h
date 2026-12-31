// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QList>
#include <QString>

// The sums LibreOffice's effects are written in: "1+height/2", "x+0.03*sin(3.14*$)". `x`, `y`, `width` and
// `height` are the shape's before anything moved it, its middle and its size as parts of the slide's; `$` is how far the effect is.
class Formula
{
public:
    struct Shape {
        double x = 0, y = 0, width = 0, height = 0;
    };

    Formula() = default;
    explicit Formula(const QString &text);
    // Nothing in it, or nothing to be understood.
    bool isEmpty() const { return m_steps.isEmpty(); }
    double value(const Shape &shape, double t = 0) const;

private:
    enum Kind { Number, X, Y, Width, Height, Time, Add, Subtract, Multiply, Divide, Negate, Function1, Minimum, Maximum };
    struct Step {
        Kind kind;
        double number = 0;
        double (*function)(double) = nullptr;
    };
    struct Reader;
    // In the order they are done, on a stack.
    QList<Step> m_steps;
};
