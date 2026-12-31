// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QtQml/qqml.h>

// The colours picked so far, newest first. Lives for the session only.
class RecentColors : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QStringList colors MEMBER m_colors NOTIFY colorsChanged)
    // How many the row keeps: the swatch grid sizes itself from it.
    Q_PROPERTY(int limit READ limit CONSTANT)

public:
    explicit RecentColors(QObject *parent = nullptr) : QObject(parent) {}

    int limit() const { return 12; }

    // `hex` is whatever spelling ColorMath::toHex produced, and is compared as
    // a string: the same colour picked twice moves to the front instead of
    // taking a second slot, so the row stays twelve *different* colours.
    Q_INVOKABLE void remember(const QString &hex);

signals:
    void colorsChanged();

private:
    QStringList m_colors;
};
