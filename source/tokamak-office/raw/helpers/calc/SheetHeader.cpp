// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SheetHeader.h"
#include "view/LokKeys.h"
#include "view/Marks.h"

#include <QCursor>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QQuickWindow>
#include <QSGTextNode>
#include <QTextLayout>
#include <cmath>

namespace
{
constexpr qreal levelStep = 15, boxSize = 11, edgeReach = 4;
}

SheetHeader::SheetHeader(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
    setClip(true);
    setAcceptedMouseButtons(Qt::LeftButton | Qt::RightButton);
    setAcceptHoverEvents(true);
    connect(this, &SheetHeader::colorsChanged, this, &QQuickItem::update);
}

void SheetHeader::setView(DocumentView *view)
{
    if (m_view == view) return;
    if (m_view) m_view->disconnect(this);
    m_view = view;
    if (view) {
        connect(view, &DocumentView::scrolled, this, &SheetHeader::place);
        connect(view, &DocumentView::placed, this, &QQuickItem::update);
        connect(view->sheetGeometry(), &SheetGeometry::changed, this, &SheetHeader::place);
    }
    Q_EMIT viewChanged();
    place();
}

void SheetHeader::setVertical(bool vertical)
{
    if (m_vertical == vertical) return;
    m_vertical = vertical;
    Q_EMIT viewChanged();
    place();
}

void SheetHeader::setFont(const QFont &font)
{
    if (m_font == font) return;
    m_font = font;
    m_digits = 0;
    Q_EMIT fontChanged();
    place();
}

qreal SheetHeader::gutter() const
{
    // A place more than there are levels: the buttons in the corner count from none open.
    return m_levels ? (m_levels + 1) * ::levelStep + 2 : 0;
}

qreal SheetHeader::levelStep() const { return ::levelStep; }

static QVariantMap fold(int level, int number, bool folded)
{
    return {{QStringLiteral("level"), level}, {QStringLiteral("number"), number}, {QStringLiteral("folded"), folded}};
}

void SheetHeader::askFold(int level, int number, bool folded, const QVariantList &before)
{
    QVariantMap change = fold(level, number, folded);
    change.insert(QStringLiteral("columns"), !m_vertical);
    change.insert(QStringLiteral("before"), before);
    Q_EMIT foldAsked(change);
}

void SheetHeader::showLevel(int level)
{
    QVariantList before;
    for (int at = 0; at < axis().groups().size(); ++at)
        for (const SheetAxis::Group &group : axis().groups().at(at)) before << fold(at, group.number, group.folded);
    askFold(level, -1, false, before);
}

bool SheetHeader::foldAt(int index, bool folded)
{
    const auto &levels = axis().groups();
    for (int i = 0; i < levels.size(); ++i) {
        const int level = folded ? int(levels.size()) - 1 - i : i;
        for (const SheetAxis::Group &group : levels.at(level)) {
            if (group.folded == folded || index < group.first || index > group.last) continue;
            askFold(level, group.number, folded, {fold(level, group.number, !folded)});
            return true;
        }
    }
    return false;
}

// As wide as the longest number in sight, and with room for the groups.
void SheetHeader::place()
{
    if (!m_view) return;
    const int levels = int(axis().groups().size());
    const int digits = m_vertical ? std::max(3, int(QString::number(m_view->indexAt(true, m_view->height()) + 1).size())) : 1;
    if (levels != m_levels || digits != m_digits) {
        m_levels = levels;
        m_digits = digits;
        const QFontMetricsF metrics(m_font);
        if (m_vertical) setImplicitWidth(gutter() + std::ceil(metrics.horizontalAdvance(QLatin1Char('0')) * digits) + 16);
        else setImplicitHeight(gutter() + std::ceil(metrics.height()) + 7);
        Q_EMIT levelsChanged();
    }
    update();
}

bool SheetHeader::mirrored() const
{
    return !m_vertical && m_view && m_view->sheetGeometry()->mirrored();
}

qreal SheetHeader::along(const QPointF &point) const
{
    return m_vertical ? point.y() : mirrored() ? width() - point.x() : point.x();
}

QRectF SheetHeader::across(qreal from, qreal size, qreal start, qreal end) const
{
    if (m_vertical) return {start, from, end - start, size};
    return {mirrored() ? width() - from - size : from, start, size, end - start};
}

QList<SheetHeader::Shown> SheetHeader::shown() const
{
    QList<Shown> list;
    if (!m_view || !axis().count()) return list;
    const SheetAxis &axis = this->axis();
    const double f = m_view->factor();
    const qreal ratio = window()->effectiveDevicePixelRatio();
    const int frozen = m_view->sheetGeometry()->frozen(m_vertical);
    const qreal held = m_vertical ? m_view->frozen().height() : m_view->frozen().width();
    const auto run = [&](int index, int end, qreal until) {
        int before = index - 1;
        while (index < end) {
            const double size = axis.size(index, f);
            // The next one that is seen, wherever that is.
            if (size == 0) {
                const int next = axis.at(axis.start(index, f), f);
                if (next <= index) return;
                index = next;
                continue;
            }
            const qreal from = m_view->edgeOf(m_vertical, index);
            if (from >= until) return;
            list << Shown{index, from, size / ratio, index > before + 1 || (index > 0 && axis.hidden(index - 1))};
            before = index++;
        }
    };
    run(0, frozen, length());
    run(std::max(frozen, m_view->indexAt(m_vertical, held)), axis.count(), length());
    return list;
}

QList<SheetHeader::Fold> SheetHeader::folds() const
{
    QList<Fold> list;
    if (!m_view) return list;
    const double f = m_view->factor();
    const qreal ratio = window()->effectiveDevicePixelRatio();
    for (int level = 0; level < axis().groups().size(); ++level) {
        const qreal middle = 2 + level * ::levelStep + ::levelStep / 2;
        for (const SheetAxis::Group &group : axis().groups().at(level)) {
            const qreal from = m_view->edgeOf(m_vertical, group.first);
            const qreal size = (axis().start(group.last + 1, f) - axis().start(group.first, f)) / ratio;
            if (from > length() + boxSize || from + size < -boxSize) continue;
            const qreal box = group.folded ? from - std::floor(boxSize / 2) : from + 2;
            list << Fold{across(box, boxSize, middle - boxSize / 2, middle + boxSize / 2), group.folded ? QRectF() : across(box + boxSize, std::max(0.0, size - boxSize - 5), middle - 0.5, middle + 0.5), level, group};
        }
    }
    return list;
}

QSGNode *SheetHeader::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    delete old;
    if (!m_view || width() < 1 || height() < 1) return nullptr;
    auto *root = new QSGNode;
    const auto add = [root](const QList<QRectF> &list, const QColor &color) {
        if (!list.isEmpty()) root->appendChildNode(Marks::rectangles(list, color));
    };
    const qreal ratio = window()->effectiveDevicePixelRatio(), hair = std::max(1.0, std::floor(ratio)) / ratio;
    const qreal deep = m_vertical ? width() : height(), start = gutter();
    const QList<Shown> list = shown();
    const QRect cursor = m_view->cursorCells();
    const QList<QRect> ranges = m_view->selectedCells();
    const int most = m_view->sheetGeometry()->axis(!m_vertical).count() - 1;
    const qreal held = m_vertical ? m_view->frozen().height() : m_view->frozen().width();
    const int frozen = m_view->sheetGeometry()->frozen(m_vertical);

    add({QRectF(0, 0, width(), height())}, m_color);
    QList<QRectF> touched, picked, lines, doubled;
    QTextOption option;
    option.setWrapMode(QTextOption::NoWrap);
    std::vector<std::unique_ptr<QTextLayout>> layouts;
    QSGTextNode *plain = window()->createTextNode(), *strong = window()->createTextNode();
    plain->setColor(m_textColor);
    strong->setColor(m_pickedTextColor);
    for (QSGTextNode *node : {plain, strong}) {
        node->setRenderType(QSGTextNode::RenderType(QQuickWindow::textRenderType()));
        node->setFiltering(QSGTexture::Nearest);
    }
    QFont bold = m_font;
    bold.setWeight(QFont::DemiBold);
    const QFontMetricsF metrics(m_font), heavy(bold);
    for (const Shown &one : list) {
        qreal from = one.from, size = one.size;
        // The part of it that is under the ones that stay.
        const qreal under = one.index >= frozen ? std::max(0.0, held - from) : 0;
        from += under;
        size -= under;
        if (size <= 0) continue;
        const auto in = [&](const QRect &cells) { return m_vertical ? cells.top() <= one.index && one.index <= cells.bottom() : cells.left() <= one.index && one.index <= cells.right(); };
        bool isTouched = ranges.isEmpty() && !cursor.isEmpty() && in(cursor), isPicked = false;
        for (const QRect &range : ranges) {
            if (!in(range)) continue;
            isTouched = true;
            isPicked = isPicked || (m_vertical ? range.left() == 0 && range.right() >= most : range.top() == 0 && range.bottom() >= most);
        }
        const QRectF area = across(from, size, start, deep);
        if (isPicked) picked << area;
        else if (isTouched) touched << area;
        lines << across(from + size - hair, hair, start, deep);
        if (one.afterHidden) doubled << across(from - hair + 2 * hair, 2 * hair, start, deep);

        const QString name = m_vertical ? QString::number(one.index + 1) : SheetGeometry::columnName(one.index);
        const QFontMetricsF &with = isTouched ? heavy : metrics;
        const qreal wide = with.horizontalAdvance(name), high = with.height();
        // The whole of it, so that it goes under with its cells.
        const QRectF room = across(one.from, one.size, start, deep);
        if (m_vertical ? room.height() < high * 0.7 : room.width() < wide + 2) continue;
        if (under > 0 && (m_vertical ? room.center().y() - high / 2 < held : (mirrored() ? width() - room.center().x() : room.center().x()) - wide / 2 < held)) continue;
        auto layout = std::make_unique<QTextLayout>(name, isTouched ? bold : m_font);
        layout->setTextOption(option);
        layout->beginLayout();
        QTextLine line = layout->createLine();
        line.setLineWidth(1000);
        layout->endLayout();
        const QPointF at(room.center().x() - wide / 2, room.center().y() - high / 2);
        (isTouched ? strong : plain)->addTextLayout(QPointF(std::round(at.x() * ratio), std::round(at.y() * ratio)) / ratio, layout.get());
        layouts.push_back(std::move(layout));
    }
    add(touched, m_touchedColor);
    add(picked, m_pickedColor);
    add(lines, m_lineColor);
    add(doubled, m_textColor);
    root->appendChildNode(plain);
    root->appendChildNode(strong);

    // The groups, and a line between them and the names, and between those and the sheet.
    QList<QRectF> boxes, signs, insides;
    for (const Fold &fold : folds()) {
        if (!fold.line.isEmpty()) signs << fold.line;
        boxes << fold.box;
        insides << fold.box.adjusted(hair, hair, -hair, -hair);
        const QPointF middle(std::round(fold.box.center().x() * ratio) / ratio, std::round(fold.box.center().y() * ratio) / ratio);
        signs << QRectF(middle.x() - 3, middle.y() - hair / 2, 6, hair);
        if (fold.group.folded) signs << QRectF(middle.x() - hair / 2, middle.y() - 3, hair, 6);
    }
    add(boxes, m_textColor);
    add(insides, m_color);
    add(signs, m_textColor);
    QList<QRectF> ends{across(0, length(), deep - hair, deep)};
    if (start > 0) ends << across(0, length(), start - hair, start);
    if (frozen > 0) ends << across(held - hair, hair, start, deep);
    add(ends, m_lineColor);
    return root;
}

QVariantList SheetHeader::pickedWith(int index) const
{
    QVariantList list;
    bool among = false;
    if (m_view) {
        const int most = m_view->sheetGeometry()->axis(!m_vertical).count() - 1;
        for (const QRect &range : m_view->selectedCells()) {
            const bool whole = m_vertical ? range.left() == 0 && range.right() >= most : range.top() == 0 && range.bottom() >= most;
            if (!whole) continue;
            const int first = m_vertical ? range.top() : range.left(), last = m_vertical ? range.bottom() : range.right();
            among = among || (first <= index && index <= last);
            list << first << last;
        }
    }
    return among ? list : QVariantList{index, index};
}

bool SheetHeader::picked(int index) const
{
    if (!m_view) return false;
    const int most = m_view->sheetGeometry()->axis(!m_vertical).count() - 1;
    for (const QRect &range : m_view->selectedCells()) {
        if (m_vertical ? range.top() <= index && index <= range.bottom() && range.left() == 0 && range.right() >= most
                       : range.left() <= index && index <= range.right() && range.top() == 0 && range.bottom() >= most) return true;
    }
    return false;
}

int SheetHeader::edgeAt(qreal at) const
{
    for (const Shown &one : shown()) {
        const qreal end = one.from + one.size;
        // Just past the edge before hidden ones, it is the last of those that is pulled out.
        if (one.afterHidden && at >= one.from && at <= one.from + edgeReach) return one.index - 1;
        if (std::abs(at - end) <= std::min(edgeReach, one.size / 3)) return one.index;
        if (one.from > at + edgeReach) break;
    }
    return -1;
}

int SheetHeader::resizeTo() const
{
    if (m_resizing < 0) return 0;
    const qreal size = std::max(0.0, m_resizeAt - m_resizeFrom);
    return qRound(size * window()->effectiveDevicePixelRatio() / m_view->factor());
}

void SheetHeader::pick(int index, int modifiers)
{
    using Map = QVariantMap;
    const auto typed = [](const char *type, int value) { return Map{{QStringLiteral("type"), QLatin1String(type)}, {QStringLiteral("value"), QString::number(value)}}; };
    m_view->document()->run(m_vertical ? QStringLiteral("SelectRow") : QStringLiteral("SelectColumn"),
                            {{m_vertical ? QStringLiteral("Row") : QStringLiteral("Col"), typed("long", index)}, {QStringLiteral("Modifier"), typed("short", modifiers)}});
}

void SheetHeader::hover(const QPointF &point)
{
    const qreal deep = m_vertical ? point.x() : point.y(), at = along(point);
    Qt::CursorShape shape = Qt::ArrowCursor;
    int hovered = -1;
    if (m_view && deep >= gutter()) {
        hovered = m_view->indexAt(m_vertical, at);
        if (edgeAt(at) >= 0 && !m_view->readOnly()) shape = m_vertical ? Qt::SplitVCursor : Qt::SplitHCursor;
    }
    if (cursor().shape() != shape) setCursor(shape);
    if (hovered != m_hovered) {
        m_hovered = hovered;
        Q_EMIT hoveredChanged();
    }
}

void SheetHeader::hoverMoveEvent(QHoverEvent *event) { hover(event->position()); }

void SheetHeader::hoverLeaveEvent(QHoverEvent *)
{
    m_hovered = -1;
    Q_EMIT hoveredChanged();
}

void SheetHeader::mousePressEvent(QMouseEvent *event)
{
    if (!m_view || !m_view->document()) return event->ignore();
    const qreal deep = m_vertical ? event->position().x() : event->position().y(), at = along(event->position());
    if (deep < gutter()) {
        for (const Fold &fold : folds()) {
            if (!fold.box.adjusted(-2, -2, 2, 2).contains(event->position())) continue;
            askFold(fold.level, fold.group.number, !fold.group.folded, {::fold(fold.level, fold.group.number, fold.group.folded)});
            return;
        }
        return;
    }
    const int index = m_view->indexAt(m_vertical, at);
    if (event->button() == Qt::RightButton) {
        if (!picked(index)) pick(index, 0);
        Q_EMIT menuAsked(index, event->position());
        return;
    }
    if (const int edge = edgeAt(at); edge >= 0 && !m_view->readOnly()) {
        m_resizing = edge;
        m_resizeFrom = m_view->edgeOf(m_vertical, edge);
        m_resizeAt = m_resizeFrom + axis().size(edge, m_view->factor()) / window()->effectiveDevicePixelRatio();
        m_pointer = at - m_resizeAt;
        return;
    }
    m_picking = m_pickedLast = index;
    if (m_view->writingFormula()) return;
    m_view->forceActiveFocus(Qt::MouseFocusReason);
    pick(index, LokKeys::modifiers(event->modifiers()) & (0x1000 | 0x2000));
    m_autoScroll.start(30, this);
}

void SheetHeader::mouseMoveEvent(QMouseEvent *event)
{
    if (!m_view) return;
    const qreal at = along(event->position());
    if (m_resizing >= 0) {
        const qreal to = std::max(m_resizeFrom, at - m_pointer);
        if (!m_resized && std::abs(to - m_resizeAt) < 2) return;
        m_resized = true;
        m_resizeAt = to;
        Q_EMIT resizingChanged();
        return;
    }
    if (m_picking < 0) return;
    m_pointer = at;
    const int index = m_view->indexAt(m_vertical, std::clamp(at, 0.0, length() - 1));
    if (index == m_pickedLast) return;
    m_pickedLast = index;
    // As with Shift held: from the first one to here.
    if (!m_view->writingFormula()) pick(index, 0x1000 | (LokKeys::modifiers(event->modifiers()) & 0x2000));
}

void SheetHeader::timerEvent(QTimerEvent *event)
{
    if (event->timerId() != m_autoScroll.timerId()) return QQuickItem::timerEvent(event);
    if (m_picking < 0 || m_picking == m_pickedLast) return;
    const qreal by = m_pointer < 0 ? m_pointer : std::max(0.0, m_pointer - length());
    if (by == 0) return;
    m_view->scrollBy(m_vertical ? 0 : by / 4, m_vertical ? by / 4 : 0, false);
    const int index = m_view->indexAt(m_vertical, std::clamp(m_pointer, 0.0, length() - 1));
    if (index == m_pickedLast) return;
    m_pickedLast = index;
    pick(index, 0x1000);
}

void SheetHeader::mouseReleaseEvent(QMouseEvent *)
{
    m_autoScroll.stop();
    if (m_resizing >= 0) {
        const int index = m_resizing, to = resizeTo();
        const bool moved = std::exchange(m_resized, false) && (to != axis().twips(index) || axis().hidden(index));
        m_resizing = -1;
        Q_EMIT resizingChanged();
        if (moved && std::abs(to - axis().size(index, m_view->factor()) / m_view->factor()) > 0.5 / m_view->factor()) Q_EMIT resized(index, to);
        return;
    }
    if (m_picking >= 0 && m_view && m_view->writingFormula()) Q_EMIT named(std::min(m_picking, m_pickedLast), std::max(m_picking, m_pickedLast));
    m_picking = -1;
}

void SheetHeader::mouseDoubleClickEvent(QMouseEvent *event)
{
    const qreal at = along(event->position());
    if (m_view && (m_vertical ? event->position().x() : event->position().y()) >= gutter())
        if (const int edge = edgeAt(at); edge >= 0) return Q_EMIT fitAsked(edge);
    mousePressEvent(event);
}

void SheetHeader::mouseUngrabEvent()
{
    m_autoScroll.stop();
    m_picking = -1;
    if (m_resizing < 0) return;
    m_resizing = -1;
    m_resized = false;
    Q_EMIT resizingChanged();
}

void SheetHeader::wheelEvent(QWheelEvent *event)
{
    // As over the sheet itself.
    if (m_view) QCoreApplication::sendEvent(m_view, event);
}
