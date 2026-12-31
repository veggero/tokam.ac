// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <algorithm>
#include <cmath>

#include <QColor>
#include <QObject>
#include <QString>
#include <QVariant>
#include <QVariantMap>
#include <QVector3D>
#include <QtQml/qqml.h>

// The colour picker's hex spellings, and the conversions to linear light and Oklab.
class ColorMath : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit ColorMath(QObject *parent = nullptr) : QObject(parent) {}

    // "#rrggbb", or "#rrggbbaa" once the colour is not opaque.
    Q_INVOKABLE static QString toHex(qreal r, qreal g, qreal b, qreal a, bool alwaysAlpha = false);
    // { r, g, b, a } from any of the 3/4/6/8-digit spellings, or null.
    Q_INVOKABLE static QVariant parseHex(const QString &text);
    Q_INVOKABLE static qreal wrapHue(qreal hue);
    Q_INVOKABLE static qreal clamp01(qreal x) { return std::clamp(x, 0.0, 1.0); }
    // The colour's channels in linear light, which is what a 3D material's factors are.
    Q_INVOKABLE static QVector3D linearRgb(const QColor &color);
    // The sRGB curve: a channel as written to linear light, and back.
    static double toLinear(double encoded) { return encoded <= 0.04045 ? encoded / 12.92 : std::pow((encoded + 0.055) / 1.055, 2.4); }
    static double toEncoded(double linear) { return linear <= 0.0031308 ? linear * 12.92 : 1.055 * std::pow(linear, 1 / 2.4) - 0.055; }
    // An sRGB colour in Oklab (L, a, b), and back, clipped into range.
    static QVector3D toOklab(const QColor &color);
    static QColor fromOklab(const QVector3D &lab, qreal alpha = 1);
};
