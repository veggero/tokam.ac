// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Languages.h"

#include <KLanguageName>

#include <QLocale>

QString Languages::name(const QString &code)
{
    if (code.isEmpty() || code == QLatin1String("zxx")) return {};
    const QString underscored = QString(code).replace(QLatin1Char('-'), QLatin1Char('_'));
    const QString whole = KLanguageName::nameForCode(underscored);
    if (!whole.isEmpty()) return whole.at(0).toUpper() + whole.mid(1);
    const QLocale locale(underscored);
    QString language = KLanguageName::nameForCode(underscored.section(QLatin1Char('_'), 0, 0));
    if (language.isEmpty()) language = QLocale::languageToString(locale.language());
    if (!language.isEmpty()) language[0] = language.at(0).toUpper();
    if (!underscored.contains(QLatin1Char('_'))) return language;
    return QStringLiteral("%1 (%2)").arg(language, locale.nativeTerritoryName());
}
