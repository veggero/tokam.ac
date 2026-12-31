// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QCborMap>

#include <functional>

// LibreOffice's own file and folder dialogs have no screen to open on: it is given ones that ask the window,
// which shows the desktop's. Whatever of LibreOffice's needs a file then gets it, and goes on.
namespace FilePicker
{
// `ask` tells the window what to choose: id, folder, save, several, title, name, start, filters
// [[name, patterns]], filter. It may be called from inside a request, which then waits for the answer.
void install(const QByteArray &office, std::function<void(const QCborMap &)> ask);
// What was chosen, nothing when it was given up; and the filter it was chosen with, or -1.
void answer(int id, const QStringList &urls, int filter);
}
