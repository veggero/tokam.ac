// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DialogPictures.h"

#include <QBuffer>
#include <QGuiApplication>
#include <QImage>
#include <QPalette>

namespace
{
// LibreOffice's own colours, without a desktop to ask for them.
constexpr QRgb Face = 0xffefefef, Chosen = 0xff000080, Edge = 0xff808080, Ink = 0xff3a3a38, Page = 0xfffafafa;

template<typename Change>
void eachPixel(QImage &image, Change change)
{
    for (int y = 0; y < image.height(); ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) line[x] = change(line[x]);
    }
}

QRgb withAlpha(QRgb color, int alpha) { return (color & 0xffffff) | (QRgb(alpha) << 24); }
bool isWhite(QRgb pixel) { return pixel == 0xffffffff || pixel == Page; }
bool isGrey(QRgb pixel) { return qRed(pixel) == qGreen(pixel) && qGreen(pixel) == qBlue(pixel); }

QString written(const QImage &image)
{
    QByteArray bytes;
    QBuffer out(&bytes);
    out.open(QIODevice::WriteOnly);
    // Not made small: it is read again at once.
    image.save(&out, "PNG", 100);
    return QStringLiteral("data:image/png;base64,") + QString::fromLatin1(bytes.toBase64());
}

// The white around what is drawn goes, to lie on what is behind it.
void clearAround(QImage &image)
{
    const auto clear = [&](int x, int y, int dx, int dy) {
        for (; image.valid(x, y) && (isWhite(image.pixel(x, y)) || !qAlpha(image.pixel(x, y))); x += dx, y += dy) image.setPixel(x, y, 0);
    };
    for (int y = 0; y < image.height(); ++y) {
        clear(0, y, 1, 0);
        clear(image.width() - 1, y, -1, 0);
    }
    for (int x = 0; x < image.width(); ++x) {
        clear(x, 0, 0, 1);
        clear(x, image.height() - 1, 0, -1);
    }
}

// The colour on a button that picks one: a rectangle of it with an edge.
QColor swatchOf(const QImage &image)
{
    if (image.width() < 20 || image.width() > 60 || image.height() > 24 || image.pixel(0, 0) != Edge) return {};
    const QRgb inside = image.pixel(1, 1);
    for (int y = 1; y < image.height() - 1; ++y)
        for (int x = 1; x < image.width() - 1; ++x)
            if (image.pixel(x, y) != inside) return {};
    return inside == Face ? QColor(Qt::transparent) : QColor::fromRgb(inside);
}
}

DialogPictures::Picture DialogPictures::ofDesktop(const QString &url, Kind kind)
{
    const qsizetype comma = url.indexOf(QLatin1Char(','));
    QImage image;
    if (!url.startsWith(QLatin1String("data:image")) || !image.loadFromData(QByteArray::fromBase64(QStringView(url).mid(comma + 1).toLatin1()))) return {url};
    image = image.convertToFormat(QImage::Format_ARGB32);

    const QPalette palette = QGuiApplication::palette();
    const QRgb text = palette.color(QPalette::Text).rgb(), base = palette.color(QPalette::Base).rgb(), accent = palette.color(QPalette::Highlight).rgb();
    if (kind == Icon) {
        if (const QColor swatch = swatchOf(image); swatch.isValid()) return {url, swatch, false, false, image.size()};
        if (image.height() <= 32 && image.width() <= 32) {
            const int right = image.width() - 1, bottom = image.height() - 1;
            const bool around = isWhite(image.pixel(0, 0)) || isWhite(image.pixel(right, bottom / 2)) || isWhite(image.pixel(right / 2, bottom));
            if (around) clearAround(image);
            if (qGray(text) < 128) return {around ? written(image) : url, {}, false, false, image.size()};
            eachPixel(image, [&](QRgb pixel) {
                const QRgb color = pixel | 0xff000000;
                return color == Ink || color == 0xff000000 ? withAlpha(text, qAlpha(pixel)) : color == Page ? withAlpha(base, qAlpha(pixel)) : pixel;
            });
            return {written(image), {}, false, false, image.size()};
        }
    }
    const QRgb first = image.pixel(0, 0), last = image.pixel(image.width() - 1, image.height() - 1);
    const bool white = first == 0xffffffff || last == 0xffffffff, edged = !white && first == last && first != Face && qAlpha(first) == 255;
    bool grey = kind != Paper;
    eachPixel(image, [&](QRgb pixel) {
        grey = grey && (isGrey(pixel) || (kind == Drawing && pixel == Chosen));
        return pixel;
    });
    // Dark on light, whatever it is of, is the text's colour on what is behind.
    eachPixel(image, [&](QRgb pixel) {
        if (pixel == Face && (kind != Icon || grey)) return 0u;
        if (kind == Drawing && pixel == Chosen) return accent;
        return grey ? withAlpha(text, qAlpha(pixel) * (255 - qRed(pixel)) / 255) : pixel;
    });
    if (kind == Drawing && white && !grey) clearAround(image);
    return {written(image), {}, white && !grey, edged, image.size()};
}
