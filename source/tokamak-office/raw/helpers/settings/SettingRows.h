// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QVariantMap>
#include <QtQml/qqml.h>

// How the fields of the panels write their numbers and draw their choices.
class SettingRows : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
public:
    using QObject::QObject;

    // `format` is { scale, decimals, showSign }, each optional.
    Q_INVOKABLE static QString formatNumber(double value, const QVariantMap &format);
    // "buttons", "chips" or "list": what options of these widths fit a row of `width` as.
    Q_INVOKABLE static QString choiceStyle(const QVariantList &buttonWidths, const QVariantList &chipWidths, double width, double padding, double chipPadding);
};
