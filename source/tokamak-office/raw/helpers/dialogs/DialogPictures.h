// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QColor>
#include <QSize>
#include <QString>

// The pictures LibreOffice gives of parts of its dialogs, in the desktop's colours rather than its own greys.
namespace DialogPictures
{
enum Kind {
    Icon, // A small one: dark on light, or the other way round.
    Drawing, // What is clicked in: letters, bullets, a dial.
    Paper, // How the document will look, whose colours are its own.
};

struct Picture {
    QString url;
    // Only a colour, where it is that. One with no colour of its own is transparent.
    QColor swatch;
    // Whether it is drawn on white, and whether it has an edge of its own.
    bool white = false, edged = false;
    QSize size;
};

Picture ofDesktop(const QString &url, Kind kind);
}
