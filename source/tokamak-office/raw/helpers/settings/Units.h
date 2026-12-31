// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QtQml/qqml.h>

// The unit lengths are written in: the one chosen in the settings, or the country's.
class Units : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "mm", "cm", "in" or "pt"; empty in the settings follows the country.
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY changed)
    // 1/100 mm in one of it.
    Q_PROPERTY(qreal hundredths READ hundredths NOTIFY changed)
    Q_PROPERTY(int decimals READ decimals NOTIFY changed)
    // What an arrow or a notch of the wheel moves by.
    Q_PROPERTY(qreal step READ step NOTIFY changed)

public:
    explicit Units(QObject *parent = nullptr);

    QString name() const { return m_name; }
    void setName(const QString &name);
    qreal hundredths() const;
    int decimals() const;
    qreal step() const;
    // A length of 1/100 mm as a paper's or a margin's is said, without the unit.
    Q_INVOKABLE QString measure(qreal length) const;
    // Whether two lengths of 1/100 mm are the same but for rounding.
    Q_INVOKABLE static bool near(qreal one, qreal other) { return qAbs(one - other) < 30; }

Q_SIGNALS:
    void changed();

private:
    QString m_name;
};
