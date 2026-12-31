// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QColor>
#include <QObject>
#include <QString>
#include <QVariant>
#include <QVariantMap>
#include <QtQml/qqml.h>

// What the colour picker holds while open, in HSV, so a black keeps its hue and a grey its saturation.
class ColorPicker : public QObject {
    Q_OBJECT
    QML_ELEMENT

    // Hue in degrees, the rest 0..1.
    Q_PROPERTY(qreal hue MEMBER m_hue WRITE setHue NOTIFY changed)
    Q_PROPERTY(qreal saturation MEMBER m_saturation NOTIFY changed)
    Q_PROPERTY(qreal value MEMBER m_value NOTIFY changed)
    Q_PROPERTY(qreal alpha MEMBER m_alpha WRITE setAlpha NOTIFY changed)
    // Off for properties with no alpha channel.
    Q_PROPERTY(bool showAlpha MEMBER m_showAlpha NOTIFY changed)
    // Which numbers the channel row shows: 0 = RGB, 1 = HSL.
    Q_PROPERTY(int entryMode MEMBER m_entryMode NOTIFY changed)
    Q_PROPERTY(QColor color READ color NOTIFY changed)
    Q_PROPERTY(QString hexText READ hexText NOTIFY changed)
    // { h, s, l }, with the saturation remembered at the two lightnesses that cannot report one.
    Q_PROPERTY(QVariantMap hsl READ hsl NOTIFY changed)

public:
    using QObject::QObject;

    QColor color() const;
    QString hexText() const;
    QVariantMap hsl() const;

    void setHue(qreal hue);
    void setAlpha(qreal alpha);

    Q_INVOKABLE void setSaturationValue(qreal saturation, qreal value);
    // A colour or its string spelling; hue and saturation the triple cannot express are kept.
    Q_INVOKABLE void setFromColor(const QVariant &c, bool notify = true);
    // False leaves the picker untouched, so a half-typed "#12" does nothing.
    Q_INVOKABLE bool applyHex(const QString &text);
    Q_INVOKABLE QString channelName(int channel) const { return QString(QLatin1Char((m_entryMode == 0 ? "RGBA" : "HSLA")[channel])); }
    Q_INVOKABLE int channelMax(int channel) const;
    Q_INVOKABLE int channelValue(int channel) const;
    Q_INVOKABLE void setChannel(int channel, qreal v);
    // One HSL channel in its own units (h 0..360, s and l 0..1).
    Q_INVOKABLE void setHslChannel(int channel, qreal v);
    // Back to `initial`, silently: what opening the popup does.
    Q_INVOKABLE void reset(const QVariant &initial);

signals:
    void changed();
    // Live, on every drag step and keystroke that parses.
    void picked(const QColor &color);

private:
    void sync(bool notify);
    void setFromRgb(qreal r, qreal g, qreal b, qreal a, bool notify);

    qreal m_hue = 0;
    qreal m_saturation = 0;
    qreal m_value = 1;
    qreal m_alpha = 1;
    bool m_showAlpha = true;
    int m_entryMode = 0;
    qreal m_hslSaturation = 0;
};
