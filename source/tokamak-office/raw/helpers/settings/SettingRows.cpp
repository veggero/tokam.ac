// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SettingRows.h"

#include <cmath>

QString SettingRows::formatNumber(double value, const QVariantMap &format)
{
    const double v = value * format.value(QStringLiteral("scale"), 1.0).toDouble();
    const int decimals = format.value(QStringLiteral("decimals"), -1).toInt();
    QString text;
    if (decimals >= 0) {
        text = QString::number(v, 'f', decimals);
    } else if (std::abs(v - std::round(v)) < 1e-9) {
        text = QString::number(std::round(v), 'f', 0);
    } else {
        // Trailing zeros go, but one decimal stays: a fraction never reads as a count.
        text = QString::number(v, 'f', 2);
        while (text.endsWith(QLatin1Char('0')) && !text.endsWith(QLatin1String(".0"))) text.chop(1);
    }
    // A true minus, and a plus where the range makes the sign news.
    if (text.startsWith(QLatin1Char('-'))) {
        if (text.mid(1).toDouble() == 0) text = text.mid(1);
        else text.replace(0, 1, QChar(0x2212));
    } else if (format.value(QStringLiteral("showSign")).toBool() && v > 0 && text.toDouble() != 0) {
        text.prepend(QLatin1Char('+'));
    }
    return text;
}

QString SettingRows::choiceStyle(const QVariantList &buttonWidths, const QVariantList &chipWidths, double width, double padding, double chipPadding)
{
    if (buttonWidths.size() < 2 || width <= 0) return QStringLiteral("list");
    double total = 0;
    for (const QVariant &w : buttonWidths) total += w.toDouble() + 2 * padding;
    // Joined buttons, when all of them fit the row.
    if (buttonWidths.size() <= 4 && total <= width) return QStringLiteral("buttons");
    // Chips wrap, and a handful of them on two lines still reads as one choice.
    if (chipWidths.size() <= 8) {
        int lines = 1;
        double x = 0;
        for (const QVariant &w : chipWidths) {
            const double chip = w.toDouble() + 2 * chipPadding;
            if (x > 0 && x + chip > width) { ++lines; x = 0; }
            x += chip + chipPadding / 2;
        }
        if (lines <= 2) return QStringLiteral("chips");
    }
    return QStringLiteral("list");
}
