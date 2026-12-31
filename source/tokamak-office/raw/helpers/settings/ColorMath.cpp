// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ColorMath.h"

#include <QRegularExpression>

using namespace Qt::StringLiterals;

namespace {
int byteOf(qreal channel) { return int(std::round(ColorMath::clamp01(channel) * 255)); }
QString hex2(qreal channel) { return u"%1"_s.arg(byteOf(channel), 2, 16, u'0'); }
}

qreal ColorMath::wrapHue(qreal hue) {
    if (!std::isfinite(hue)) return 0;
    const qreal w = std::fmod(hue, 360);
    return w < 0 ? w + 360 : w;
}

QString ColorMath::toHex(qreal r, qreal g, qreal b, qreal a, bool alwaysAlpha) {
    const QString base = u'#' + hex2(r) + hex2(g) + hex2(b);
    return alwaysAlpha || byteOf(a) < 255 ? base + hex2(a) : base;
}

QVariant ColorMath::parseHex(const QString &text) {
    QString s = text.trimmed().toLower();
    if (s.startsWith(u'#')) s.remove(0, 1);
    static const QRegularExpression digits(u"^[0-9a-f]+$"_s);
    const bool shortForm = s.size() == 3 || s.size() == 4;
    if (!digits.match(s).hasMatch() || !(shortForm || s.size() == 6 || s.size() == 8)) return QVariant::fromValue(nullptr);
    QList<qreal> bytes;
    for (int i = 0; i < s.size(); i += shortForm ? 1 : 2)
        bytes.append((shortForm ? QString(2, s.at(i)) : s.mid(i, 2)).toInt(nullptr, 16) / 255.0);
    return QVariantMap{ { u"r"_s, bytes.at(0) }, { u"g"_s, bytes.at(1) }, { u"b"_s, bytes.at(2) },
                        { u"a"_s, bytes.size() > 3 ? bytes.at(3) : 1.0 } };
}

QVector3D ColorMath::linearRgb(const QColor &color) {
    return QVector3D(float(toLinear(color.redF())), float(toLinear(color.greenF())), float(toLinear(color.blueF())));
}

QVector3D ColorMath::toOklab(const QColor &color) {
    const double r = toLinear(color.redF()), g = toLinear(color.greenF()), b = toLinear(color.blueF());
    const double l = std::cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    const double m = std::cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    const double s = std::cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return QVector3D(float(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s), float(1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s),
                     float(0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s));
}

QColor ColorMath::fromOklab(const QVector3D &lab, qreal alpha) {
    const double lightness = lab.x(), a = lab.y(), b = lab.z();
    const double l = std::pow(lightness + 0.3963377774 * a + 0.2158037573 * b, 3);
    const double m = std::pow(lightness - 0.1055613458 * a - 0.0638541728 * b, 3);
    const double s = std::pow(lightness - 0.0894841775 * a - 1.2914855480 * b, 3);
    const auto channel = [](double v) { return std::clamp(toEncoded(std::clamp(v, 0.0, 1.0)), 0.0, 1.0); };
    return QColor::fromRgbF(float(channel(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s)),
                            float(channel(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s)),
                            float(channel(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)), float(alpha));
}
