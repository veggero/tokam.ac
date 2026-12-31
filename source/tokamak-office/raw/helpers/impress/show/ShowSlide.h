// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "Timeline.h"

#include <QCborValue>
#include <QHash>
#include <QImage>
#include <QRectF>
#include <QStringList>
#include <QVariantList>

#include <memory>

// One slide as LibreOffice drew it, in the pieces its animations move. Rectangles are parts of the slide's size.
struct ShowSlide {
    struct Layer {
        QString name; // of the shape, or "shape_n" for one of its paragraphs; empty for what never moves
        QRectF bounds; // the shape's, what its effects reckon with
        QRectF rect; // where the picture is: only what has something in it
        QImage picture;
        QImage dressed; // the same in the font and with the underline an effect gives it, if one does
        Timeline::Layer colors;
    };
    // A shape that does something when it is clicked: { does, where }.
    struct Link {
        QRectF rect;
        QString shape, does;
        QVariant where;
    };
    int index = -1;
    QString hash;
    QSize picture; // in pixels
    QList<Layer> layers;
    Timeline timeline;
    QList<Link> links;
    QVariantList media; // { rect, shape, file, name, loop, mute, volume, commanded }
    QHash<QString, QRectF> triggers; // what starts a sequence of its own when it is clicked
    QStringList notes;

    // What Protocol::RenderSlide and show.mjs's `slide` answered, and what the first did once `dress` was called, for a slide of `size`
    // hundredths of a millimetre. May run in any thread.
    static std::shared_ptr<const ShowSlide> read(const QCborValue &drawn, const QCborValue &dressed, const QJsonObject &told, const QSizeF &size);
};
using ShowSlidePtr = std::shared_ptr<const ShowSlide>;
