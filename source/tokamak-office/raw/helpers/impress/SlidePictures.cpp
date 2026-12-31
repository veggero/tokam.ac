// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SlidePictures.h"

#include "Protocol.h"

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QTimerEvent>

SlidePictures *SlidePictures::of(OfficeDocument *document)
{
    auto *pictures = document->findChild<SlidePictures *>(QString(), Qt::FindDirectChildrenOnly);
    return pictures ? pictures : new SlidePictures(document);
}

SlidePictures::SlidePictures(OfficeDocument *document)
    : QObject(document)
    , m_document(document)
    , m_size(document->partMode() == 0 ? document->size() : QSize())
{
    connect(document, &OfficeDocument::callback, this, &SlidePictures::onCallback);
    connect(document, &OfficeDocument::infoChanged, this, [this] {
        if (m_document->partMode() == 0) m_size = m_document->size();
        // Those of slides that are gone.
        const QStringList hashes = m_document->partHashes();
        m_entries.removeIf([&](const auto &entry) { return !hashes.contains(entry.key().first); });
        m_queue.removeIf([&](const Key &key) { return !m_entries.contains(key); });
        Q_EMIT stale();
    });
    connect(document, &OfficeDocument::statusChanged, this, [this] {
        m_drawing = false;
        m_queue.clear();
        for (Entry &entry : m_entries) entry.current = false, entry.drawn = 0;
        Q_EMIT stale();
    });
}

void SlidePictures::onCallback(int type, const QString &payload)
{
    if (type != LOK_CALLBACK_INVALIDATE_TILES) return;
    // "EMPTY, part, mode" or "x, y, width, height, part, mode", the last ones left out where all are meant.
    const QStringList said = payload.split(QLatin1Char(','));
    const int at = said.at(0).trimmed() == QLatin1String("EMPTY") ? 1 : 4;
    const QString hash = said.size() > at ? m_document->partHashes().value(said.at(at).trimmed().toInt()) : QString();
    bool any = false;
    for (auto entry = m_entries.begin(); entry != m_entries.end(); ++entry) {
        if (!hash.isEmpty() && entry.key().first != hash) continue;
        any = any || entry->current;
        entry->current = false;
    }
    // Not at every letter typed.
    if (any && !m_staleDue.isActive()) m_staleDue.start(300, this);
}

void SlidePictures::timerEvent(QTimerEvent *event)
{
    if (event->timerId() != m_staleDue.timerId()) return;
    m_staleDue.stop();
    Q_EMIT stale();
}

QImage SlidePictures::picture(int part, int mode, int width)
{
    const QString hash = m_document->partHashes().value(part);
    if (hash.isEmpty() || width <= 0) return {};
    const Key key(hash, mode);
    Entry &entry = m_entries[key];
    entry.width = qMax(entry.width, width);
    if ((!entry.current || entry.drawn < entry.width) && !m_queue.contains(key)) {
        m_queue.append(key);
        next();
    }
    return entry.image;
}

void SlidePictures::next()
{
    if (m_drawing || m_queue.isEmpty() || m_size.isEmpty() || m_document->status() != OfficeDocument::Ready) return;
    // The ones next to the slide edited before those further away.
    const QStringList hashes = m_document->partHashes();
    const auto away = [&](const Key &key) { return qAbs(hashes.indexOf(key.first) - m_document->part()); };
    const Key key = m_queue.takeAt(std::min_element(m_queue.cbegin(), m_queue.cend(), [&](const Key &a, const Key &b) { return away(a) < away(b); }) - m_queue.cbegin());
    const int part = int(hashes.indexOf(key.first));
    const auto entry = m_entries.find(key);
    if (part < 0 || entry == m_entries.end()) return next();
    // A page for notes is as large as the engine says it is.
    const bool slide = key.second == 0;
    const QSize size = slide ? m_size : QSize(m_size.height(), m_size.width());
    const int width = entry->width, height = qRound(qreal(width) * size.height() / size.width());
    m_drawing = true;
    entry->drawn = width;
    entry->current = true;
    QCborArray message{Protocol::PaintPart, part, key.second, width, height};
    if (slide) message << size.width() << size.height();
    m_document->ask(message, [this, self = QPointer(this), key](const QCborValue &answer) {
        if (!self) return;
        m_drawing = false;
        const QCborArray said = answer.toArray();
        const QByteArray bytes = said.at(2).toByteArray();
        const int width = int(said.at(0).toInteger()), height = int(said.at(1).toInteger());
        const auto entry = m_entries.find(key);
        if (entry != m_entries.end() && width > 0 && bytes.size() >= qsizetype(width) * height * 4) {
            entry->image = QImage(reinterpret_cast<const uchar *>(bytes.constData()), width, height, width * 4, QImage::Format_ARGB32_Premultiplied).copy();
            Q_EMIT changed();
        }
        next();
    });
}

SlidePicture::SlidePicture(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
}

void SlidePicture::setDocument(OfficeDocument *document)
{
    if (m_document == document) return;
    m_document = document;
    if (m_pictures) m_pictures->disconnect(this);
    m_pictures = document ? SlidePictures::of(document) : nullptr;
    if (m_pictures) {
        connect(m_pictures, &SlidePictures::changed, this, &QQuickItem::polish);
        connect(m_pictures, &SlidePictures::stale, this, &QQuickItem::polish);
    }
    polish();
    Q_EMIT documentChanged();
}

void SlidePicture::setPart(int part)
{
    if (m_part == part) return;
    m_part = part;
    polish();
    Q_EMIT partChanged();
}

void SlidePicture::setMode(int mode)
{
    if (m_mode == mode) return;
    m_mode = mode;
    polish();
    Q_EMIT partChanged();
}

void SlidePicture::setBorderColor(const QColor &color)
{
    m_borderColor = color;
    update();
}

void SlidePicture::updatePolish()
{
    if (!m_pictures || !window() || !isVisible()) return;
    const QImage image = m_pictures->picture(m_part, m_mode, qCeil(width() * window()->effectiveDevicePixelRatio()));
    if (image.cacheKey() == m_image.cacheKey()) return;
    m_image = image;
    update();
}

void SlidePicture::geometryChange(const QRectF &geometry, const QRectF &old)
{
    QQuickPaintedItem::geometryChange(geometry, old);
    if (geometry.size() != old.size()) polish();
}

void SlidePicture::itemChange(ItemChange change, const ItemChangeData &data)
{
    QQuickPaintedItem::itemChange(change, data);
    if (change == ItemVisibleHasChanged || change == ItemDevicePixelRatioHasChanged || change == ItemSceneChange) polish();
}

void SlidePicture::paint(QPainter *painter)
{
    const QRectF frame = QRectF(0, 0, width(), height()).adjusted(0.5, 0.5, -0.5, -0.5);
    QPainterPath path;
    path.addRoundedRect(frame, m_radius, m_radius);
    painter->setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
    if (m_image.isNull()) painter->fillPath(path, Qt::white);
    else {
        QBrush brush(m_image);
        brush.setTransform(QTransform::fromScale(width() / m_image.width(), height() / m_image.height()));
        painter->fillPath(path, brush);
    }
    painter->setPen(QPen(m_borderColor, 1));
    painter->drawPath(path);
}
