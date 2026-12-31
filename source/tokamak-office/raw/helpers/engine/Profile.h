// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QStringList>

// The LibreOffice user profile an engine runs in: made for it and gone with it,
// but for what a person adds, which is the application's: the words of the dictionary and of the autocorrection,
// AutoText, table styles, patterns and gradients, the gallery, templates and colors.
namespace Profile
{
void prepare(const QString &folder);
// The languages there is a spelling dictionary for ("en_US"), the desktop's first.
QStringList spellingLanguages();
}
