// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QImage>
#include <QList>
#include <QRect>
#include <QString>

// The picture of a text cut into its letters, or its words, in the order they are read. LibreOffice does not say
// where they are: they are found by the gaps between them. The pieces make up the whole picture.
QList<QRect> lettersOf(const QImage &picture, const QString &text, bool words);
