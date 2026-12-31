// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QStringList>

// The LibreOffice user profile an engine runs in: made for it and gone with it,
// but for the words added to the dictionary and to the autocorrection, which are the application's.
namespace Profile
{
void prepare(const QString &folder);
// The languages there is a spelling dictionary for ("en_US"), the desktop's first.
QStringList spellingLanguages();
}
