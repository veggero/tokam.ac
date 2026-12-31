// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Units.h"

#include <QLocale>
#include <QSettings>

namespace
{
QString ofCountry() { return QLocale::system().measurementSystem() == QLocale::ImperialUSSystem ? QStringLiteral("in") : QStringLiteral("mm"); }
}

Units::Units(QObject *parent)
    : QObject(parent)
    , m_name(QSettings().value(QStringLiteral("Editing/units")).toString())
{
    if (m_name.isEmpty()) m_name = ofCountry();
}

void Units::setName(const QString &name)
{
    QSettings().setValue(QStringLiteral("Editing/units"), name);
    m_name = name.isEmpty() ? ofCountry() : name;
    Q_EMIT changed();
}

qreal Units::hundredths() const
{
    if (m_name == QLatin1String("cm")) return 1000;
    if (m_name == QLatin1String("in")) return 2540;
    if (m_name == QLatin1String("pt")) return 2540 / 72.0;
    return 100;
}

int Units::decimals() const
{
    return m_name == QLatin1String("mm") || m_name == QLatin1String("pt") ? 1 : 2;
}

qreal Units::step() const
{
    if (m_name == QLatin1String("cm")) return 0.1;
    if (m_name == QLatin1String("in")) return 0.05;
    return m_name == QLatin1String("pt") ? 1 : 0.5;
}

QString Units::measure(qreal length) const
{
    return QLocale().toString(length / hundredths(), 'f', m_name == QLatin1String("mm") ? 0 : m_name == QLatin1String("in") ? 2 : 1);
}
