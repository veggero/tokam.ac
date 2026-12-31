// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ColorPicker.h"

#include "ColorMath.h"

#include <cmath>

using namespace Qt::StringLiterals;

namespace {
// The colour at a hue in degrees and the rest 0..1.
QColor fromHsv(qreal hue, qreal saturation, qreal value) { return QColor::fromHsvF(float(hue / 360), float(saturation), float(value)); }
}

QColor ColorPicker::color() const {
    QColor c = fromHsv(m_hue, m_saturation, m_value);
    c.setAlphaF(float(m_showAlpha ? m_alpha : 1));
    return c;
}

QString ColorPicker::hexText() const {
    const QColor c = color();
    return ColorMath::toHex(c.redF(), c.greenF(), c.blueF(), c.alphaF());
}

QVariantMap ColorPicker::hsl() const {
    const QColor c = fromHsv(m_hue, m_saturation, m_value);
    const qreal l = c.lightnessF();
    return { { u"h"_s, m_hue }, { u"s"_s, l <= 0 || l >= 1 ? m_hslSaturation : c.hslSaturationF() }, { u"l"_s, l } };
}

void ColorPicker::sync(bool notify) {
    const QColor c = fromHsv(m_hue, m_saturation, m_value);
    if (c.lightnessF() > 0 && c.lightnessF() < 1) m_hslSaturation = c.hslSaturationF();
    emit changed();
    if (notify) emit picked(color());
}

void ColorPicker::setHue(qreal hue) {
    if (!std::isfinite(hue)) return;
    m_hue = ColorMath::wrapHue(hue);
    sync(true);
}

void ColorPicker::setAlpha(qreal alpha) {
    if (!std::isfinite(alpha)) return;
    m_alpha = ColorMath::clamp01(alpha);
    sync(true);
}

void ColorPicker::setSaturationValue(qreal saturation, qreal value) {
    if (!std::isfinite(saturation) || !std::isfinite(value)) return;
    m_saturation = ColorMath::clamp01(saturation);
    m_value = ColorMath::clamp01(value);
    sync(true);
}

void ColorPicker::setFromRgb(qreal r, qreal g, qreal b, qreal a, bool notify) {
    const QColor c = QColor::fromRgbF(float(r), float(g), float(b));
    const qreal v = c.valueF(), s = c.hsvSaturationF();
    if (v > 0 && s > 0) m_hue = c.hsvHueF() * 360;
    if (v > 0) m_saturation = s;
    m_value = v;
    m_alpha = a;
    sync(notify);
}

void ColorPicker::setFromColor(const QVariant &c, bool notify) {
    const QColor col = c.userType() == QMetaType::QString ? QColor(c.toString()) : c.value<QColor>();
    if (!col.isValid()) return;
    setFromRgb(col.redF(), col.greenF(), col.blueF(), col.alphaF(), notify);
}

bool ColorPicker::applyHex(const QString &text) {
    const QVariant parsed = ColorMath::parseHex(text);
    if (parsed.isNull()) return false;
    const QVariantMap rgba = parsed.toMap();
    setFromRgb(rgba.value(u"r"_s).toReal(), rgba.value(u"g"_s).toReal(), rgba.value(u"b"_s).toReal(),
               m_showAlpha ? rgba.value(u"a"_s).toReal() : 1, true);
    return true;
}

void ColorPicker::reset(const QVariant &initial) {
    m_hslSaturation = 0;
    setFromColor(initial, false);
}

int ColorPicker::channelMax(int channel) const {
    if (channel == 3 || m_entryMode == 0) return 255;
    return channel == 0 ? 360 : 100;
}

int ColorPicker::channelValue(int channel) const {
    if (channel == 3) return std::round(m_alpha * 255);
    if (m_entryMode == 0) {
        const QColor c = color();
        return std::round((channel == 0 ? c.redF() : channel == 1 ? c.greenF() : c.blueF()) * 255);
    }
    const QVariantMap h = hsl();
    return channel == 0 ? std::round(m_hue) : std::round(h.value(channel == 1 ? u"s"_s : u"l"_s).toReal() * 100);
}

void ColorPicker::setChannel(int channel, qreal v) {
    if (!std::isfinite(v)) return;
    if (channel == 3) return setAlpha(v / 255);
    if (m_entryMode != 0) return setHslChannel(channel, channel == 0 ? v : v / 100);
    const QColor c = color();
    qreal rgb[3] = { c.redF(), c.greenF(), c.blueF() };
    rgb[channel] = ColorMath::clamp01(v / 255);
    setFromRgb(rgb[0], rgb[1], rgb[2], m_alpha, true);
}

void ColorPicker::setHslChannel(int channel, qreal v) {
    if (!std::isfinite(v)) return;
    const QVariantMap current = hsl();
    qreal t[3] = { m_hue, current.value(u"s"_s).toReal(), current.value(u"l"_s).toReal() };
    t[channel] = channel == 0 ? ColorMath::wrapHue(v) : ColorMath::clamp01(v);
    // A saturation set at L=0 cannot be read back off the colour.
    if (channel == 1) m_hslSaturation = t[1];
    const QColor c = QColor::fromHslF(float(t[0] / 360), float(t[1]), float(t[2]));
    m_hue = t[0];
    if (c.valueF() > 0) m_saturation = c.hsvSaturationF();
    m_value = c.valueF();
    sync(true);
}
