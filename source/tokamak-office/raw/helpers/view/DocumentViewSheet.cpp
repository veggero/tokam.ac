// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// What a DocumentView does for a sheet: where its cells are, and what is marked on them.

#include "DocumentView.h"
#include "Marks.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <algorithm>
#include <cmath>

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

using namespace Marks;

QRectF DocumentView::mirrored(const QRectF &area) const
{
    return sheet() && m_sheet->mirrored() ? QRectF(width() - area.right(), area.top(), area.width(), area.height()) : area;
}

QPointF DocumentView::mirrored(const QPointF &point) const
{
    return sheet() && m_sheet->mirrored() ? QPointF(width() - point.x(), point.y()) : point;
}

void DocumentView::relayoutSheet()
{
    const SheetAxis &columns = m_sheet->columns(), &rows = m_sheet->rows();
    if (!columns.count() || !rows.count() || m_document->status() != OfficeDocument::Ready) return;
    const double f = factor();
    const qreal s = scale(), w = columns.start(columns.count(), f) / f, h = rows.start(rows.count(), f) / f;
    const qreal x = columns.start(m_sheet->frozenColumns(), f) / f, y = rows.start(m_sheet->frozenRows(), f) / f;
    m_frozen = QSizeF(x, y);
    m_whole = QSizeF(w, h) * s;
    m_pieces << Piece{QRectF(x, y, w - x, h - y), QPointF(x, y) * s};
    if (y > 0) m_pieces << Piece{QRectF(x, 0, w - x, y), QPointF(x * s, 0), false, true};
    if (x > 0) m_pieces << Piece{QRectF(0, y, x, h - y), QPointF(0, y * s), true, false};
    if (x > 0 && y > 0) m_pieces << Piece{QRectF(0, 0, x, y), QPointF(), true, true};
    fitContentToScroll();
}

void DocumentView::fitContentToScroll()
{
    const QSizeF seen(m_scroll.x() + width(), m_scroll.y() + height());
    m_content = (m_document ? QSizeF(m_document->size()) * scale() : QSizeF()).expandedTo(seen).boundedTo(m_whole.expandedTo(QSizeF(width(), height())));
}

qreal DocumentView::edgeOf(bool vertical, int index) const
{
    const qreal r = ratio(), at = m_sheet->axis(vertical).start(index, factor()) / r;
    if (index < m_sheet->frozen(vertical)) return at;
    return at - std::round((vertical ? m_scroll.y() : m_scroll.x()) * r) / r;
}

int DocumentView::indexAt(bool vertical, qreal at) const
{
    const qreal held = (vertical ? m_frozen.height() : m_frozen.width()) * scale();
    if (at >= held) at += vertical ? m_scroll.y() : m_scroll.x();
    return m_sheet->axis(vertical).at(at * ratio(), factor());
}

QRectF DocumentView::cellsToView(const QRect &cells) const
{
    if (cells.isEmpty()) return {};
    const auto end = [this](bool vertical, int last) {
        const qreal at = m_sheet->axis(vertical).start(last + 1, factor()) / ratio();
        const qreal held = (vertical ? m_frozen.height() : m_frozen.width()) * scale();
        return last < m_sheet->frozen(vertical) ? at : std::max(held, at - (vertical ? m_scroll.y() : m_scroll.x()));
    };
    return mirrored(QRectF(QPointF(edgeOf(false, cells.left()), edgeOf(true, cells.top())), QPointF(end(false, cells.right()), end(true, cells.bottom()))));
}

QPoint DocumentView::cellAt(const QPointF &point) const
{
    const QPointF at = mirrored(point);
    return {indexAt(false, at.x()), indexAt(true, at.y())};
}

// The cell at a point, with how far into it as the fraction.
QPointF DocumentView::gridPlace(const QPointF &point) const
{
    if (!sheet()) return {};
    const QPointF at = mirrored(point);
    const auto place = [this](bool vertical, qreal at) {
        const int index = indexAt(vertical, at);
        const qreal from = edgeOf(vertical, index), size = m_sheet->axis(vertical).size(index, factor()) / ratio();
        return index + (size > 0 ? std::clamp((at - from) / size, 0.0, 0.999) : 0);
    };
    return {place(false, at.x()), place(true, at.y())};
}

void DocumentView::showCells(const QRect &cells)
{
    if (!sheet() || cells.isEmpty() || m_pieces.isEmpty()) return;
    const auto by = [this](bool vertical, int first, int last) {
        if (first < m_sheet->frozen(vertical)) return 0.0;
        const qreal from = edgeOf(vertical, first), to = edgeOf(vertical, last + 1), room = vertical ? height() : width();
        const qreal held = (vertical ? m_frozen.height() : m_frozen.width()) * scale();
        const qreal on = to > room ? std::min(to - room, from - held) : 0;
        return from - on < held ? from - held : on;
    };
    const QPointF to(by(false, cells.left(), cells.right()), by(true, cells.top(), cells.bottom()));
    if (!to.isNull()) scrollBy(to.x(), to.y(), false);
}

void DocumentView::setCopiedCells(const QList<QRect> &cells)
{
    if (m_copied == cells) return;
    m_copied = cells;
    update();
    Q_EMIT copiedCellsChanged();
}

// Which cells a rectangle of LibreOffice's is, which it gives at the zoom it was told.
QRect DocumentView::cellsOf(const QRect &twips) const
{
    if (twips.isEmpty() || !m_level) return {};
    const double f = Protocol::tileSize / double(m_level);
    const auto first = [f](const SheetAxis &axis, int at) { return axis.at(std::round((at + 0.5) * f) + 0.5, f); };
    const auto last = [f](const SheetAxis &axis, int at) { return axis.at(std::round((at + 0.5) * f) - 0.5, f); };
    const SheetAxis &columns = m_sheet->columns(), &rows = m_sheet->rows();
    return QRect(QPoint(first(columns, twips.x()), first(rows, twips.y())), QPoint(last(columns, twips.x() + twips.width()), last(rows, twips.y() + twips.height())));
}

// In a sheet from right to left, what is written in a cell is not told in its mirror, as the rest is.
QRect DocumentView::inCell(const QRect &twips) const
{
    if (!sheet() || !m_sheet->mirrored() || m_cell.isEmpty() || twips.isNull()) return twips;
    return QRect(QPoint(m_cell.left() + m_cell.right() - twips.right(), twips.top()), twips.size());
}

void DocumentView::readCells()
{
    m_cells.clear();
    for (const QRect &r : std::as_const(m_saidCells))
        if (const QRect cells = cellsOf(r); !cells.isEmpty()) m_cells << cells;
    // More than one cell when they are merged.
    if (const QRect cells = cellsOf(m_cell); !m_cursor.isEmpty() && cells.contains(m_cursor.topLeft())) m_cursor = QRect(m_cursor.topLeft(), cells.bottomRight());
}

// Where the cursor is, said before the view was there.
void DocumentView::takeCursor()
{
    const QVariantMap cell = m_document->cell();
    if (!sheet() || !cell.contains(QStringLiteral("column"))) return;
    m_cursorShown = true;
    m_cell = cell.value(QStringLiteral("rectangle")).toRect();
    m_cursor = QRect(cell.value(QStringLiteral("column")).toInt(), cell.value(QStringLiteral("row")).toInt(), 1, 1);
    readCells();
}

void DocumentView::sheetPartChanged()
{
    if (!sheet()) return;
    m_places.insert(m_placeName, {m_scroll, m_cursor.topLeft()});
    m_placeName = m_document->partHashes().value(m_document->part());
    m_scroll = m_places.value(m_placeName).scroll;
    m_cursor = m_cell = m_fillArea = QRect();
    m_cells.clear();
    m_saidCells.clear();
    m_references.clear();
    // It is not said again when it is where the last sheet's was.
    takeCursor();
}

void DocumentView::onSheetCallback(int type, const QString &payload)
{
    switch (type) {
    case LOK_CALLBACK_CELL_CURSOR: {
        const QStringList n = payload.split(QLatin1Char(','));
        const QPoint before = m_cursor.isEmpty() ? QPoint(-1, -1) : m_cursor.topLeft();
        // It goes while its cell is written in, and while an object is selected.
        m_cursorShown = n.size() >= 6;
        if (!m_cursorShown) break;
        m_cell = rectangle(payload);
        m_cursor = QRect(n[4].trimmed().toInt(), n[5].trimmed().toInt(), 1, 1);
        readCells();
        if (m_cursor.topLeft() == before) break;
        // A sheet gone back to is where it was left, unless its cursor is not.
        if (m_pressed || (before.x() < 0 && m_places.value(m_placeName).cursor == m_cursor.topLeft())) break;
        showCells(m_cursor);
        m_showDue = true;
        break;
    }
    case LOK_CALLBACK_CELL_SELECTION_AREA: m_cellsNext = true; break;
    case LOK_CALLBACK_TEXT_SELECTION:
        if (!m_cellsNext && !payload.isEmpty()) break;
        m_saidCells.clear();
        for (const QString &part : payload.split(QLatin1Char(';'), Qt::SkipEmptyParts))
            if (const QRect r = rectangle(part); !r.isEmpty()) m_saidCells << r;
        readCells();
        break;
    case LOK_CALLBACK_CELL_AUTO_FILL_AREA: m_fillArea = rectangle(payload); break;
    case LOK_CALLBACK_REFERENCE_MARKS:
        m_references.clear();
        for (const QVariant &one : QJsonDocument::fromJson(payload.toUtf8()).object().toVariantMap().value(QStringLiteral("marks")).toList()) {
            const QVariantMap mark = one.toMap();
            if (mark.value(QStringLiteral("part")).toInt() != m_document->part()) continue;
            const QRect cells = cellsOf(rectangle(mark.value(QStringLiteral("rectangle")).toString()));
            if (!cells.isEmpty()) m_references << Reference{cells, QColor(QLatin1Char('#') + mark.value(QStringLiteral("color")).toString())};
        }
        break;
    }
}

// The part of a range that this piece shows, before any mirroring.
QRectF DocumentView::cellsIn(const Piece &piece, const QRect &cells) const
{
    const double f = factor();
    const qreal r = ratio();
    const SheetAxis &columns = m_sheet->columns(), &rows = m_sheet->rows();
    const QRectF area(QPointF(columns.start(cells.left(), f), rows.start(cells.top(), f)) / r, QPointF(columns.start(cells.right() + 1, f), rows.start(cells.bottom() + 1, f)) / r);
    // Numbers as large as a sheet's do not go into a picture.
    return area.translated(pieceOffset(piece)) & pieceInView(piece).adjusted(-20, -20, 20, 20);
}

QVariantList DocumentView::references() const
{
    QVariantList list;
    for (const Reference &reference : m_references) list << QVariantMap{{QStringLiteral("range"), SheetGeometry::rangeName(reference.cells)}, {QStringLiteral("color"), reference.color}};
    return list;
}

QPointF DocumentView::fillCorner() const
{
    constexpr QPointF nowhere(-100, -100);
    const QRect cells = m_cells.isEmpty() ? m_cursor : m_cells.first();
    if (m_cells.size() > 1 || cells.isEmpty() || m_fillArea.isEmpty() || m_readOnly || m_caretVisible || !m_object.isEmpty()) return nowhere;
    const auto scrolledAway = [this](bool vertical, int last) {
        return last >= m_sheet->frozen(vertical) && edgeOf(vertical, last + 1) <= (vertical ? m_frozen.height() : m_frozen.width()) * scale();
    };
    if (scrolledAway(false, cells.right()) || scrolledAway(true, cells.bottom())) return nowhere;
    const QRectF area = cellsToView(cells);
    return m_sheet->mirrored() ? area.bottomLeft() : area.bottomRight();
}

bool DocumentView::fillHandleAt(const QPointF &position) const
{
    if (!sheet()) return false;
    const QPointF apart = fillCorner() - position;
    return std::max(std::abs(apart.x()), std::abs(apart.y())) <= 6;
}

// LibreOffice's own handle takes more place than ours: what is next to it goes to the same cell a little further.
QPoint DocumentView::besideFill(QPoint at) const
{
    const QRect zone = m_fillArea.adjusted(-m_fillArea.width() * 2 / 3, -m_fillArea.height() * 2 / 3, m_fillArea.width() * 2 / 3, m_fillArea.height() * 2 / 3);
    if (m_fillArea.isEmpty() || !zone.contains(at)) return at;
    at.setX(at.x() < zone.center().x() ? std::max(0, zone.left() - 1) : zone.right() + 1);
    return at;
}

void DocumentView::paintMarks(QSGNode *parent, const Piece &piece) const
{
    const auto show = [&](QList<QRectF> list, const QColor &color) {
        list.removeIf([](const QRectF &r) { return r.width() <= 0 || r.height() <= 0; });
        for (QRectF &r : list) r = mirrored(r);
        if (!list.isEmpty()) parent->appendChildNode(rectangles(list, color));
    };
    // The line LibreOffice draws between cells is the last pixel of each: a frame has it in its middle.
    const auto around = [&](const QRect &cells) {
        const QRectF area = cellsIn(piece, cells);
        return area.isEmpty() ? QRectF() : area.adjusted(area.left() > 0 ? -1 : 0, area.top() > 0 ? -1 : 0, 0, 0);
    };
    const auto framed = [&](QList<QRectF> &list, const QRect &cells, qreal width) {
        if (const QRectF area = around(cells); !area.isEmpty()) frame(list, area, width);
    };

    QList<QRectF> filled, frames;
    for (const QRect &cells : m_cells) {
        if (!cells.contains(m_cursor)) {
            filled << cellsIn(piece, cells);
            continue;
        }
        // All but the cell what is typed goes to.
        const auto part = [&](int left, int top, int right, int bottom) {
            if (left <= right && top <= bottom) filled << cellsIn(piece, QRect(QPoint(left, top), QPoint(right, bottom)));
        };
        part(cells.left(), cells.top(), cells.right(), m_cursor.top() - 1);
        part(cells.left(), m_cursor.bottom() + 1, cells.right(), cells.bottom());
        part(cells.left(), m_cursor.top(), m_cursor.left() - 1, m_cursor.bottom());
        part(m_cursor.right() + 1, m_cursor.top(), cells.right(), m_cursor.bottom());
    }
    show(filled, m_selectionColor);

    for (const Reference &reference : m_references) {
        QColor soft = reference.color;
        soft.setAlphaF(0.1f);
        show({cellsIn(piece, reference.cells)}, soft);
        frames.clear();
        framed(frames, reference.cells, 2);
        show(frames, reference.color);
    }

    frames.clear();
    // Not while a picture is selected instead, which may lie over them.
    if (m_object.isEmpty()) {
        for (const QRect &cells : m_cells) framed(frames, cells, m_cells.size() == 1 ? 2 : 1);
        if (m_cells.size() != 1 && !m_cursor.isEmpty() && (m_cursorShown || m_caretVisible)) framed(frames, m_cursor, 2);
    }
    show(frames, m_accentColor);

    // White under the dashes, to be seen over the frame of the selection.
    QList<QRectF> under, dashes;
    for (const QRect &cells : m_copied) {
        const QRectF area = around(cells);
        if (area.isEmpty()) continue;
        QList<QRectF> sides;
        frame(sides, area, 2);
        under << sides;
        constexpr qreal dash = 6;
        for (const QRectF &side : std::as_const(sides)) {
            const bool down = side.height() > side.width();
            const qreal from = down ? side.top() : side.left(), to = down ? side.bottom() : side.right();
            // Each dash keeps its place on the sheet while it scrolls.
            const qreal shift = std::fmod((down ? m_scroll.y() : m_scroll.x()) + from, dash * 2);
            for (qreal at = from - shift; at < to; at += dash * 2) {
                const qreal start = std::max(from, at), end = std::min(to, at + dash);
                if (end > start) dashes << (down ? QRectF(side.left(), start, side.width(), end - start) : QRectF(start, side.top(), end - start, side.height()));
            }
        }
    }
    show(under, Qt::white);
    show(dashes, m_accentColor);

    const QPointF corner = mirrored(fillCorner());
    if (!pieceInView(piece).adjusted(-1, -1, 4, 4).contains(corner)) return;
    show({QRectF(corner.x() - 5, corner.y() - 5, 9, 9)}, Qt::white);
    show({QRectF(corner.x() - 4, corner.y() - 4, 7, 7)}, m_accentColor);
}
