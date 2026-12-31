// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DocumentView.h"
#include "engine/ClipboardBridge.h"
#include "LokKeys.h"
#include "Marks.h"

#include <QClipboard>
#include <QCursor>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImageReader>
#include <QInputMethod>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeData>
#include <QQuickWindow>
#include <QSGOpacityNode>
#include <QSGSimpleTextureNode>
#include <QStyleHints>
#include <algorithm>
#include <cmath>

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

using namespace Marks;

namespace
{
constexpr qreal smallestZoom = 0.1, largestZoom = 6;
// The page is still read at this: a view narrower than that scrolls across.
constexpr qreal leastAutomatic = 0.4;
// Zooming ends when nothing has changed for this long (ms): until then the tiles there are are stretched.
constexpr int settleTime = 120;
// Requests on their way: few, so that what is asked after a jump is not behind what no longer shows.
constexpr int atOnce = 6, aheadAtOnce = 2;
constexpr qreal handleReach = 9;
}

// Lives with the scene graph, and the textures with it.
class DocumentView::Scene : public QSGNode
{
public:
    ~Scene() override { qDeleteAll(textures); }
    QHash<Key, QSGTexture *> textures;
};

DocumentView::DocumentView(QQuickItem *parent)
    : QQuickItem(parent)
    , m_sheet(new SheetGeometry(this))
{
    setFlags(ItemHasContents | ItemIsFocusScope | ItemAcceptsInputMethod | ItemAcceptsDrops);
    setAcceptedMouseButtons(Qt::LeftButton | Qt::MiddleButton | Qt::RightButton);
    setAcceptHoverEvents(true);
    setActiveFocusOnTab(true);
    setClip(true);
    setCursor(Qt::IBeamCursor);
    m_scrolling.setDuration(140);
    m_scrolling.setEasingCurve(QEasingCurve::OutCubic);
    connect(&m_scrolling, &QVariantAnimation::valueChanged, this, [this](const QVariant &value) {
        if (m_scrolling.state() != QAbstractAnimation::Running) return;
        m_scroll = value.toPointF();
        clampScroll();
        changed();
        Q_EMIT scrolled();
    });
    connect(this, &DocumentView::selectionColorChanged, this, &QQuickItem::update);
    connect(m_sheet, &SheetGeometry::changed, this, [this] {
        if (!sheet()) return;
        readCells();
        relayout();
        if (std::exchange(m_showDue, false)) showCells(m_cursor);
    });
}

DocumentView::~DocumentView() = default;

bool DocumentView::sheet() const
{
    return m_document && m_document->kind() == OfficeDocument::Spreadsheet;
}

void DocumentView::setDocument(OfficeDocument *document)
{
    if (m_document == document) return;
    if (m_document) m_document->disconnect(this);
    m_document = document;
    const auto reset = [this] {
        m_tiles.clear();
        m_slots.clear();
        m_freeSlots.clear();
        for (int i = Protocol::tileSlots; i-- > 0;) m_freeSlots << i;
        m_caret = m_cell = m_objectRect = QRect();
        m_selection.clear();
        m_object.clear();
        m_dragged = QRectF();
        m_frozen = QSizeF();
        m_cursor = m_fillArea = QRect();
        m_cells.clear();
        m_copied.clear();
        m_references.clear();
        m_places.clear();
        m_placeName.clear();
        m_scroll = QPointF();
        m_level = 0;
    };
    reset();
    if (document) {
        connect(document, &OfficeDocument::statusChanged, this, [this, reset] {
            if (m_document->status() != OfficeDocument::Ready) reset();
            // Said only when it changes: a text begins with it.
            m_caretVisible = m_document->kind() == OfficeDocument::Text;
            relayout();
            takeCursor();
        });
        connect(document, &OfficeDocument::infoChanged, this, [this] {
            relayout();
            // The page may have another size.
            if (m_level) applyFit();
        });
        connect(document, &OfficeDocument::partChanged, this, [this] {
            // Every sheet keeps its own place; LibreOffice says where its cursor is after.
            // The parts of a text are its pages: what is selected is on the new one.
            if (m_document->kind() != OfficeDocument::Text) {
                m_selection.clear();
                m_object.clear();
            }
            sheetPartChanged();
            relayout();
            sendVisibleArea();
        });
        connect(document, &OfficeDocument::callback, this, &DocumentView::onCallback);
        connect(document, &OfficeDocument::tileReady, this, &DocumentView::onTile);
        connect(document, &QObject::destroyed, this, reset);
    }
    m_sheet->setDocument(document);
    Q_EMIT documentChanged();
    relayout();
    if (document) takeCursor();
}

qreal DocumentView::ratio() const
{
    return window() ? window()->effectiveDevicePixelRatio() : qGuiApp->devicePixelRatio();
}

int DocumentView::levelFor(qreal zoom) const
{
    const int level = std::max(1, qRound(Protocol::tileSize * 15 / (ratio() * zoom)));
    // A sheet's tiles are painted a sixteenth larger, so that has to be a whole number of twips too.
    return sheet() ? std::max(1, qRound(level / 16.0)) * 16 : level;
}

qreal DocumentView::scale() const
{
    // From the whole number of twips a tile has, so that its pixels are the screen's.
    return Protocol::tileSize / (levelFor(m_zoom) * ratio());
}

void DocumentView::setZoom(qreal zoom)
{
    setFit(NoFit);
    zoomAt(zoom, QPointF(width() / 2, height() / 2));
}

void DocumentView::zoomAt(qreal zoom, const QPointF &point)
{
    zoom = std::clamp(zoom, smallestZoom, largestZoom);
    if (qFuzzyCompare(zoom, m_zoom)) return;
    if (m_fit != NoFit && point != QPointF(-1, -1)) {
        m_fit = NoFit;
        Q_EMIT fitChanged();
    }
    m_scrolling.stop();
    const QPoint held = toDocument(point);
    const QPointF place = gridPlace(point);
    m_zoom = zoom;
    relayout();
    if (sheet()) {
        // In whole pixels a cell: far down a sheet, the same twips are another row.
        const auto edge = [this](bool vertical, qreal at) { return edgeOf(vertical, int(at)) + (at - std::floor(at)) * (edgeOf(vertical, int(at) + 1) - edgeOf(vertical, int(at))); };
        const QPointF from = mirrored(point);
        if (place.x() >= m_sheet->frozenColumns()) m_scroll.rx() += edge(false, place.x()) - from.x();
        if (place.y() >= m_sheet->frozenRows()) m_scroll.ry() += edge(true, place.y()) - from.y();
    } else {
        m_scroll += toView(QRect(held, QSize(1, 1))).topLeft() - point;
    }
    clampScroll();
    m_settling.start(settleTime, this);
    changed();
    Q_EMIT zoomChanged();
    Q_EMIT scrolled();
}

void DocumentView::setFit(Fit fit)
{
    if (m_fit == fit) return;
    m_fit = fit;
    Q_EMIT fitChanged();
    applyFit();
}

void DocumentView::applyFit()
{
    if (m_fit == NoFit || !m_document || m_document->size().isEmpty() || width() < 1 || height() < 1) return;
    QSizeF page = m_document->size();
    if (const QList<QRect> pages = m_document->pages(); !pages.isEmpty()) {
        const int at = std::clamp(this->page(), 0, int(pages.size()) - 1);
        page.setHeight(pages.at(at).height());
        if (m_layout == FacingPages) page.setWidth(pages.at(at).width() * 2);
    }
    const qreal across = (width() - 2 * m_margin - (m_layout == FacingPages ? m_margin : 0)) / (page.width() / 15);
    const qreal down = (height() - 2 * m_margin) / (page.height() / 15);
    qreal zoom = std::clamp(m_fit == FitWidth ? across : m_fit == Automatic ? std::clamp(across, leastAutomatic, 1.0) : std::min(across, down), smallestZoom, largestZoom);
    // The scale drawn is the nearest of whole twips a tile, which may be a little too large.
    const qreal finest = Protocol::tileSize * 15 / ratio();
    if (zoom >= across && finest / levelFor(zoom) > across) zoom = finest / (levelFor(zoom) + 1);
    if (qFuzzyCompare(zoom, m_zoom)) return;
    const int held = this->page();
    const bool scrolled = m_scroll.y() > 0;
    const QPoint top = scrolled ? toDocument(QPointF(width() / 2, 0)) : QPoint();
    m_zoom = zoom;
    relayout();
    if (m_fit == FitPage && m_document->pages().size() > 1) showPage(held);
    else if (scrolled) {
        m_scroll.ry() += toView(QRect(top, QSize(1, 1))).y();
        clampScroll();
        Q_EMIT this->scrolled();
    }
    m_settling.start(m_level ? settleTime : 0, this);
    Q_EMIT zoomChanged();
}

void DocumentView::settle()
{
    m_level = levelFor(m_zoom);
    if (m_document) m_document->send({Protocol::ClientZoom, Protocol::tileSize, Protocol::tileSize, m_level, m_level});
    sendVisibleArea();
    polish();
}

void DocumentView::setLayout(Layout layout)
{
    if (m_layout == layout) return;
    const int held = page();
    m_layout = layout;
    Q_EMIT layoutChanged();
    applyFit();
    relayout();
    showPage(held);
}

void DocumentView::setMargin(qreal margin)
{
    if (qFuzzyCompare(m_margin, margin)) return;
    m_margin = margin;
    Q_EMIT marginChanged();
    applyFit();
    relayout();
}

void DocumentView::setPanning(bool panning)
{
    if (m_panning == panning) return;
    m_panning = panning;
    setCursor(panning ? Qt::OpenHandCursor : Qt::IBeamCursor);
    Q_EMIT panningChanged();
}

// Where every part of the document goes.
void DocumentView::relayout()
{
    m_pieces.clear();
    m_content = QSizeF(width(), height());
    const QSizeF size = m_document && m_document->status() == OfficeDocument::Ready ? QSizeF(m_document->size()) : QSizeF();
    if (sheet()) {
        relayoutSheet();
    } else if (!size.isEmpty()) {
        const qreal s = scale();
        const QList<QRect> pages = m_document->pages();
        if (m_layout == FacingPages && !pages.isEmpty()) {
            // The first page of a book is on the right, alone.
            qreal widest = 0;
            for (const QRect &page : pages) widest = std::max<qreal>(widest, page.width() * s);
            const qreal gap = m_margin / 2;
            m_content.setWidth(std::max(width(), widest * 2 + gap + 2 * m_margin));
            const qreal spine = m_content.width() / 2;
            qreal top = m_margin, tallest = 0;
            for (int i = 0; i < pages.size(); ++i) {
                const bool right = i % 2 == 0;
                if (!right) {
                    top += tallest + gap * 2;
                    tallest = 0;
                }
                const qreal w = pages.at(i).width() * s;
                m_pieces << Piece{QRectF(pages.at(i)), QPointF(right ? spine + gap / 2 : spine - gap / 2 - w, top)};
                tallest = std::max(tallest, pages.at(i).height() * s);
            }
            m_content.setHeight(top + tallest + m_margin);
        } else {
            const QSizeF shown = size * s;
            m_content = QSizeF(std::max(width(), shown.width() + 2 * m_margin), shown.height() + 2 * m_margin);
            const bool slide = m_document->kind() != OfficeDocument::Text;
            const qreal y = slide ? std::max(m_margin, (height() - shown.height()) / 2) : m_margin;
            m_pieces << Piece{QRectF(QPointF(), size), QPointF((m_content.width() - shown.width()) / 2, y)};
        }
    }
    if (!m_level && !m_pieces.isEmpty() && width() > 0) {
        applyFit();
        settle();
    }
    clampScroll();
    changed();
    Q_EMIT scrolled();
}

void DocumentView::clampScroll()
{
    const QSizeF room = this->room();
    m_scroll.setX(std::clamp(m_scroll.x(), 0.0, std::max(0.0, room.width() - width())));
    m_scroll.setY(std::clamp(m_scroll.y(), 0.0, std::max(0.0, room.height() - height())));
    if (sheet()) fitContentToScroll();
}

void DocumentView::changed()
{
    polish();
    update();
    Q_EMIT placed();
}

// Where the document's own corner would be for this piece, on a pixel of the screen: with a
// fractional scale the view itself can start between two pixels, and each tile would round its own way.
QPointF DocumentView::pieceOffset(const Piece &piece) const
{
    const qreal s = scale(), r = ratio();
    const QPointF corner = mapToScene({});
    const qreal x = piece.target.x() - (piece.heldX ? 0 : m_scroll.x()) - piece.source.x() * s;
    const qreal y = piece.target.y() - (piece.heldY ? 0 : m_scroll.y()) - piece.source.y() * s;
    return {std::round((x + corner.x()) * r) / r - corner.x(), std::round((y + corner.y()) * r) / r - corner.y()};
}

QRectF DocumentView::pieceInView(const Piece &piece) const
{
    const qreal s = scale();
    const QPointF offset = pieceOffset(piece);
    QRectF area(offset + piece.source.topLeft() * s, piece.source.size() * s);
    QRectF room(0, 0, width(), height());
    if (sheet()) {
        if (!piece.heldX) room.setLeft(m_frozen.width() * s);
        if (!piece.heldY) room.setTop(m_frozen.height() * s);
    }
    return area & room;
}

const DocumentView::Piece *DocumentView::pieceAt(const QPointF &point) const
{
    const Piece *nearest = nullptr;
    qreal distance = 0;
    const qreal s = scale();
    for (const Piece &piece : m_pieces) {
        const QRectF area = sheet() ? pieceInView(piece) : QRectF(pieceOffset(piece) + piece.source.topLeft() * s, piece.source.size() * s);
        const qreal dx = std::max({area.left() - point.x(), 0.0, point.x() - area.right()});
        const qreal dy = std::max({area.top() - point.y(), 0.0, point.y() - area.bottom()});
        if (const qreal d = dx * dx + dy * dy; !nearest || d < distance) {
            nearest = &piece;
            distance = d;
        }
    }
    return nearest;
}

// What can be taken hold of: a line is thinner than a pointer can tell.
static QRectF reached(const QRectF &object)
{
    const qreal x = std::max(0.0, 8 - object.width()) / 2, y = std::max(0.0, 8 - object.height()) / 2;
    return object.adjusted(-x, -y, x, y);
}

const DocumentView::Piece *DocumentView::pieceOf(const QRectF &rectangle) const
{
    const Piece *nearest = nullptr;
    qreal distance = 0;
    const QPointF point = rectangle.topLeft();
    for (const Piece &piece : m_pieces) {
        // The right and the bottom of one are the next one's left and top.
        const qreal dx = std::max({piece.source.left() - point.x(), 0.0, point.x() - piece.source.right() + 1});
        const qreal dy = std::max({piece.source.top() - point.y(), 0.0, point.y() - piece.source.bottom() + 1});
        if (const qreal d = dx * dx + dy * dy; !nearest || d < distance) {
            nearest = &piece;
            distance = d;
        }
    }
    return nearest;
}

QRectF DocumentView::map(const QRectF &twips) const
{
    const Piece *piece = pieceOf(twips);
    if (!piece) return {};
    const qreal s = scale();
    return QRectF(pieceOffset(*piece) + twips.topLeft() * s, twips.size() * s);
}

QRectF DocumentView::toView(const QRect &rectangle) const
{
    return mirrored(map(QRectF(rectangle.x(), rectangle.y(), rectangle.width(), rectangle.height())));
}

QPoint DocumentView::toDocument(const QPointF &point) const
{
    const QPointF from = mirrored(point);
    const Piece *piece = pieceAt(from);
    if (!piece) return {};
    return ((from - pieceOffset(*piece)) / scale()).toPoint();
}

QRectF DocumentView::caret() const { return m_caret.isNull() ? QRectF() : toView(m_caret); }
QRectF DocumentView::cell() const { return m_cursor.isEmpty() ? QRectF() : cellsToView(m_cursor); }

QRectF DocumentView::selection() const
{
    if (!m_cells.isEmpty()) {
        QRect cells;
        for (const QRect &range : m_cells) cells |= range;
        return cellsToView(cells);
    }
    QRect all;
    for (const QRect &piece : m_selection) all |= piece;
    return all.isEmpty() ? QRectF() : toView(all);
}

QVariantList DocumentView::pages() const
{
    QVariantList list;
    if (!m_document) return list;
    const QRectF room(0, 0, width(), height());
    const QList<QRect> pages = m_document->pages();
    for (int i = 0; i < pages.size(); ++i) {
        const QRectF area = toView(pages.at(i));
        if (area.intersects(room)) list << QVariantMap{{QStringLiteral("page"), i}, {QStringLiteral("rect"), area}};
    }
    // A slide is the whole of its document.
    if (pages.isEmpty() && !sheet() && !m_document->size().isEmpty())
        list << QVariantMap{{QStringLiteral("page"), 0}, {QStringLiteral("rect"), toView(QRect(QPoint(), m_document->size()))}};
    return list;
}

int DocumentView::page() const
{
    if (!m_document) return 0;
    if (m_document->kind() != OfficeDocument::Text) return m_document->part();
    const QList<QRect> pages = m_document->pages();
    const QPointF middle(width() / 2, height() / 2);
    int nearest = 0;
    qreal distance = -1;
    for (int i = 0; i < pages.size(); ++i) {
        const QRectF area = toView(pages.at(i));
        const qreal dx = std::max({area.left() - middle.x(), 0.0, middle.x() - area.right()});
        const qreal dy = std::max({area.top() - middle.y(), 0.0, middle.y() - area.bottom()});
        if (const qreal d = dx * dx + dy * dy; distance < 0 || d < distance) {
            nearest = i;
            distance = d;
        }
    }
    return nearest;
}

QVariantMap DocumentView::object() const
{
    if (m_object.isEmpty()) return {};
    QVariantMap object = m_object;
    object.insert(QStringLiteral("rect"), toView(m_objectRect));
    QVariantList handles = object.value(QStringLiteral("handles")).toList();
    for (QVariant &handle : handles) {
        QVariantMap map = handle.toMap();
        map.insert(QStringLiteral("point"), toView(QRect(map.value(QStringLiteral("at")).toPoint(), QSize(1, 1))).topLeft());
        handle = map;
    }
    object.insert(QStringLiteral("handles"), handles);
    return object;
}

QVariantMap DocumentView::pulled() const
{
    const QVariantList handles = m_object.value(QStringLiteral("handles")).toList();
    if (m_dragged.isEmpty() || m_draggingHandle < 0 || handles.value(m_draggingHandle).toMap().value(QStringLiteral("kind")) == QLatin1String("rectangle")) return {};
    QVariantList glue;
    const QVariantList shapes = m_object.value(QStringLiteral("GluePoints")).toMap().value(QStringLiteral("shapes")).toList();
    for (const QVariant &shape : shapes) {
        QPolygonF points;
        for (const QVariant &one : shape.toMap().value(QStringLiteral("gluepoints")).toList()) {
            const QVariantMap at = one.toMap().value(QStringLiteral("point")).toMap();
            points << toView(QRect(at.value(QStringLiteral("x")).toInt(), at.value(QStringLiteral("y")).toInt(), 1, 1)).topLeft();
        }
        if (!points.boundingRect().adjusted(-handleReach, -handleReach, handleReach, handleReach).contains(m_pointerAt)) continue;
        glue.clear();
        for (const QPointF &point : std::as_const(points)) glue << point;
    }
    return {{QStringLiteral("index"), m_draggingHandle}, {QStringLiteral("to"), m_pointerAt}, {QStringLiteral("glue"), glue}};
}

void DocumentView::setScrollX(qreal x)
{
    m_scrolling.stop();
    if (qFuzzyCompare(x, m_scroll.x())) return;
    m_scroll.setX(x);
    m_following = false;
    clampScroll();
    changed();
    m_areaDue.start(80, this);
    Q_EMIT scrolled();
}

void DocumentView::setScrollY(qreal y)
{
    m_scrolling.stop();
    if (qFuzzyCompare(y, m_scroll.y())) return;
    m_scroll.setY(y);
    m_following = false;
    clampScroll();
    changed();
    m_areaDue.start(80, this);
    Q_EMIT scrolled();
}

void DocumentView::scrollBy(qreal x, qreal y, bool animated)
{
    const QPointF from = m_scroll;
    const QPointF base = m_scrolling.state() == QAbstractAnimation::Running ? m_scrolling.endValue().toPointF() : m_scroll;
    m_scrolling.stop();
    m_scroll = base + QPointF(x, y);
    clampScroll();
    const QPointF to = m_scroll;
    m_areaDue.start(80, this);
    if (animated && from != to) {
        m_scroll = from;
        m_scrolling.setStartValue(from);
        m_scrolling.setEndValue(to);
        m_scrolling.start();
    } else {
        changed();
        Q_EMIT scrolled();
    }
}

void DocumentView::show(const QRect &rectangle, bool atTop)
{
    const Piece *piece = pieceOf(rectangle);
    if (!piece) return;
    const QRectF area = map(rectangle);
    const qreal s = scale();
    const qreal left = sheet() ? m_frozen.width() * s : 0, top = sheet() ? m_frozen.height() * s : 0;
    const qreal room = sheet() ? 0 : std::min(height() / 6, 40.0);
    QPointF by;
    if (!piece->heldX) {
        if (area.right() > width()) by.setX(std::min(area.right() - width() + room, area.left() - left));
        if (area.left() - by.x() < left) by.setX(area.left() - left - (sheet() ? 0 : room));
    }
    if (!piece->heldY) {
        if (atTop) by.setY(area.top() - top - room);
        else if (area.bottom() > height()) by.setY(std::min(area.bottom() - height() + room, area.top() - top));
        if (!atTop && area.top() - by.y() < top) by.setY(area.top() - top - room);
    }
    if (!by.isNull()) scrollBy(by.x(), by.y(), false);
}

void DocumentView::showPage(int page)
{
    if (!m_document) return;
    const QList<QRect> pages = m_document->pages();
    if (page < 0 || page >= pages.size()) return;
    const QRectF area = toView(pages.at(page));
    scrollBy(0, area.top() - std::max(m_margin / 2, (height() - area.height()) / 2), false);
}

void DocumentView::showCaret()
{
    m_following = true;
    if (sheet() && !m_cursor.isEmpty() && !m_caretVisible) showCells(m_cursor);
    else if (!m_caret.isNull()) show(m_caret);
}

// Tiles.

QList<DocumentView::Key> DocumentView::tilesIn(const Piece &piece, int level, qreal around) const
{
    QList<Key> keys;
    QRectF area = pieceInView(piece);
    if (area.isEmpty() || !m_document || level <= 0) return keys;
    const qreal s = scale();
    const QPointF offset = pieceOffset(piece);
    area.adjust(-around / 2, -around, around / 2, around);
    const QRectF twips = QRectF((area.topLeft() - offset) / s, area.size() / s) & piece.source;
    if (twips.isEmpty()) return keys;
    const int mode = m_document->partMode();
    // A text's tiles have no part of their own.
    const int part = m_document->kind() == OfficeDocument::Text ? 0 : m_document->part();
    for (int y = int(twips.top() / level); y * qreal(level) < twips.bottom(); ++y)
        for (int x = int(twips.left() / level); x * qreal(level) < twips.right(); ++x) keys << Key{part, mode, level, x, y};
    return keys;
}

void DocumentView::updatePolish()
{
    if (m_moveDue) sendMove();
    request();
}

void DocumentView::tellWhenDrawn()
{
    m_tellingDrawn = true;
    polish();
}

void DocumentView::request()
{
    if (!m_document || m_document->status() != OfficeDocument::Ready || !m_level || !isVisible() || width() < 1) return;
    ++m_frame;
    const auto ask = [this](const QList<Key> &keys, int most) {
        bool all = true;
        for (const Key &key : keys) {
            Tile &tile = m_tiles[key];
            tile.used = m_frame;
            if (tile.current || tile.asked) continue;
            all = false;
            if (Protocol::tileSlots - m_freeSlots.size() >= most || m_freeSlots.isEmpty()) continue;
            const int slot = m_freeSlots.takeLast();
            tile.asked = ++m_stamp;
            tile.current = true;
            m_slots.insert(slot, key);
            m_document->send({Protocol::PaintTile, slot, m_stamp, key.part, key.mode, qint64(key.x) * key.level, qint64(key.y) * key.level, key.level, key.level});
        }
        return all;
    };
    QList<Key> visible, near;
    for (const Piece &piece : std::as_const(m_pieces)) visible << tilesIn(piece, m_level, 0);
    // From the middle of the view outwards.
    const QPointF middle = QPointF(toDocument(QPointF(width() / 2, height() / 2))) / m_level;
    const auto nearer = [&middle](const Key &a, const Key &b) {
        const auto far = [&middle](const Key &k) { return std::abs(k.x + 0.5 - middle.x()) + std::abs(k.y + 0.5 - middle.y()); };
        return far(a) < far(b);
    };
    std::sort(visible.begin(), visible.end(), nearer);
    if (ask(visible, atOnce) && !m_settling.isActive()) {
        for (const Piece &piece : std::as_const(m_pieces)) near << tilesIn(piece, m_level, height() * 0.6);
        std::sort(near.begin(), near.end(), nearer);
        ask(near, aheadAtOnce);
    }
    if (m_tellingDrawn && !visible.isEmpty() && std::all_of(visible.cbegin(), visible.cend(), [this](const Key &key) { const Tile &tile = m_tiles[key]; return tile.drawn && !tile.asked; })) {
        m_tellingDrawn = false;
        Q_EMIT drawn();
    }

    const qsizetype room = std::max<qsizetype>(96, visible.size() * 3);
    if (m_tiles.size() > room) {
        QList<std::pair<quint64, Key>> old;
        for (auto it = m_tiles.cbegin(); it != m_tiles.cend(); ++it)
            if (!it->asked && it->used != m_frame) old << std::pair(it->used, it.key());
        std::sort(old.begin(), old.end(), [](const auto &a, const auto &b) { return a.first < b.first; });
        for (qsizetype i = 0; i < old.size() && m_tiles.size() > room * 3 / 4; ++i) m_tiles.remove(old.at(i).second);
    }
}

void DocumentView::onTile(int slot, qint64 stamp)
{
    const auto place = m_slots.constFind(slot);
    if (place == m_slots.cend()) return;
    const Key key = *place;
    const auto tile = m_tiles.find(key);
    // One of before the document was opened again.
    if (tile == m_tiles.end() || tile->asked != stamp) return;
    m_slots.erase(place);
    m_freeSlots << slot;
    tile->asked = 0;
    if (const uchar *pixels = m_document->tile(slot)) {
        tile->image = QImage(pixels, Protocol::tileSize, Protocol::tileSize, Protocol::tileSize * 4, QImage::Format_ARGB32_Premultiplied).copy();
        tile->drawn = true;
    }
    polish();
    update();
}

void DocumentView::invalidate(const QString &payload)
{
    const QStringList n = payload.split(QLatin1Char(','));
    const bool everything = n.at(0).trimmed() == QLatin1String("EMPTY");
    const int first = everything ? 1 : 4;
    const int part = n.size() > first ? n.at(first).trimmed().toInt() : -1;
    const bool text = m_document->kind() == OfficeDocument::Text;
    qint64 x = 0, y = 0, w = 0, h = 0;
    if (!everything && n.size() >= 4) {
        x = n[0].trimmed().toLongLong(); y = n[1].trimmed().toLongLong();
        w = n[2].trimmed().toLongLong(); h = n[3].trimmed().toLongLong();
    }
    bool any = false;
    for (auto it = m_tiles.begin(); it != m_tiles.end(); ++it) {
        const Key &key = it.key();
        if (!text && part >= 0 && key.part != part) continue;
        const qint64 left = qint64(key.x) * key.level, top = qint64(key.y) * key.level;
        if (!everything && (left >= x + w || top >= y + h || left + key.level <= x || top + key.level <= y)) continue;
        // With a request on its way it is asked for once more when that arrives.
        it->current = false;
        any = true;
    }
    if (any) polish();
}

QSGNode *DocumentView::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    auto *scene = static_cast<Scene *>(old);
    if (!scene) {
        scene = new Scene;
        // The textures went with the last scene.
        for (Tile &tile : m_tiles) {
            if (!tile.image.isNull()) continue;
            tile.drawn = false;
            if (!tile.asked) tile.current = false;
        }
        QMetaObject::invokeMethod(this, &QQuickItem::polish, Qt::QueuedConnection);
    }
    while (QSGNode *child = scene->firstChild()) {
        scene->removeChildNode(child);
        delete child;
    }
    scene->textures.removeIf([this](const auto &entry) {
        if (m_tiles.contains(entry.key())) return false;
        delete entry.value();
        return true;
    });
    for (auto it = m_tiles.begin(); it != m_tiles.end(); ++it) {
        if (it->image.isNull()) continue;
        delete scene->textures.value(it.key());
        QSGTexture *texture = window()->createTextureFromImage(it->image);
        texture->setHorizontalWrapMode(QSGTexture::ClampToEdge);
        texture->setVerticalWrapMode(QSGTexture::ClampToEdge);
        scene->textures.insert(it.key(), texture);
        it->image = QImage();
    }

    const qreal s = scale();
    const int exact = levelFor(m_zoom);
    const auto draw = [&](QSGNode *parent, const Piece &piece, const Key &key) {
        QSGTexture *texture = scene->textures.value(key);
        if (!texture) return false;
        auto *node = new QSGSimpleTextureNode;
        node->setFlag(QSGNode::OwnedByParent);
        node->setTexture(texture);
        node->setFiltering(key.level == exact ? QSGTexture::Nearest : QSGTexture::Linear);
        const QPointF offset = pieceOffset(piece);
        // LibreOffice draws a sheet that goes from right to left as its own image in a mirror.
        if (sheet() && m_sheet->mirrored()) node->setTextureCoordinatesTransform(QSGSimpleTextureNode::MirrorHorizontally);
        node->setRect(mirrored(QRectF(offset + QPointF(qreal(key.x) * key.level, qreal(key.y) * key.level) * s, QSizeF(key.level, key.level) * s)));
        parent->appendChildNode(node);
        return true;
    };
    const bool several = m_pieces.size() > 1 || sheet();
    for (const Piece &piece : std::as_const(m_pieces)) {
        const QRectF area = pieceInView(piece);
        if (area.isEmpty()) continue;
        QSGNode *parent = scene;
        if (several) {
            parent = clipped(mirrored(area));
            scene->appendChildNode(parent);
        }
        const QList<Key> wanted = tilesIn(piece, m_level, 0);
        const bool hole = std::any_of(wanted.cbegin(), wanted.cend(), [&](const Key &key) { return !scene->textures.contains(key); });
        if (hole && !wanted.isEmpty()) {
            // What there is of other zoom levels, stretched, until these arrive: the nearest levels last, on top.
            QList<Key> others;
            for (auto it = scene->textures.keyBegin(); it != scene->textures.keyEnd(); ++it)
                if (it->level != m_level && it->part == wanted.first().part && it->mode == wanted.first().mode) others << *it;
            std::sort(others.begin(), others.end(), [this](const Key &a, const Key &b) { return std::abs(a.level - m_level) > std::abs(b.level - m_level); });
            for (const Key &key : std::as_const(others)) draw(parent, piece, key);
        }
        for (const Key &key : wanted) draw(parent, piece, key);

        QList<QRectF> marked;
        for (const QRect &r : std::as_const(m_selection)) {
            if (several && pieceOf(r) != &piece && !piece.source.intersects(r)) continue;
            const QRectF at = QRectF(pieceOffset(piece) + QPointF(r.topLeft()) * s, QSizeF(r.width(), r.height()) * s) & QRectF(0, 0, width(), height());
            if (!at.isEmpty()) marked << mirrored(at);
        }
        if (!marked.isEmpty()) parent->appendChildNode(rectangles(marked, m_selectionColor));
        if (sheet()) paintMarks(parent, piece);
        if (m_draggingObject && !m_dragged.isEmpty() && m_draggingHandle < 0) {
            // The object itself follows the pointer, as it looks now.
            const QPointF moved = m_dragged.topLeft() - toView(m_objectRect).topLeft();
            auto *faded = new QSGOpacityNode;
            faded->setFlag(QSGNode::OwnedByParent);
            faded->setOpacity(0.6);
            QSGClipNode *frame = clipped(reached(m_dragged));
            auto *shift = new QSGTransformNode;
            shift->setFlag(QSGNode::OwnedByParent);
            QMatrix4x4 matrix;
            matrix.translate(float(moved.x()), float(moved.y()));
            shift->setMatrix(matrix);
            for (const Key &key : wanted) draw(shift, piece, key);
            frame->appendChildNode(shift);
            faded->appendChildNode(frame);
            parent->appendChildNode(faded);
        }
    }
    return scene;
}

void DocumentView::geometryChange(const QRectF &geometry, const QRectF &old)
{
    QQuickItem::geometryChange(geometry, old);
    if (geometry.size() == old.size()) return;
    applyFit();
    relayout();
    m_areaDue.start(80, this);
}

void DocumentView::itemChange(ItemChange change, const ItemChangeData &data)
{
    QQuickItem::itemChange(change, data);
    if (change == ItemDevicePixelRatioHasChanged || change == ItemSceneChange) {
        if (m_level) m_settling.start(0, this);
        relayout();
    } else if (change == ItemVisibleHasChanged && data.boolValue) {
        polish();
    }
}

void DocumentView::sendVisibleArea()
{
    if (!m_document || m_pieces.isEmpty()) return;
    const QPoint from = toDocument(mirrored(QPointF(sheet() ? m_frozen.width() * scale() + 1 : 0, sheet() ? m_frozen.height() * scale() + 1 : 0)));
    const QSize size(qRound(width() / scale()), qRound(height() / scale()));
    m_document->send({Protocol::VisibleArea, std::max(0, from.x()), std::max(0, from.y()), size.width(), size.height()});
    // What makes LibreOffice see to the rows there, past the ones it had: it cannot be clicked in there before.
    if (sheet()) m_document->ask({Protocol::CommandValues, QStringLiteral(".uno:ViewRowColumnHeaders?x=%1&y=%2&width=%3&height=%4").arg(std::max(0, from.x())).arg(std::max(0, from.y())).arg(size.width()).arg(size.height())}, [](const QCborValue &) {});
}

void DocumentView::centreNextOn(const QPoint &point)
{
    if (!m_document) return;
    m_document->send({Protocol::VisibleArea, point.x(), point.y(), 2, 2});
    m_areaDue.start(0, this);
}

void DocumentView::draw(const QVariantList &strokes, bool twice)
{
    if (!m_document) return;
    for (const QVariant &stroke : strokes) {
        const QVariantList points = stroke.toList();
        const int clicks = twice && &stroke == &strokes.last() ? 2 : 1;
        const auto at = [&](int type, const QVariant &where) {
            const QPoint point = where.toPointF().toPoint();
            m_document->send({Protocol::Mouse, 0, type, point.x(), point.y(), clicks, LokKeys::buttons(Qt::LeftButton), 0});
        };
        if (points.isEmpty()) continue;
        at(LOK_MOUSEEVENT_MOUSEMOVE, points.first());
        at(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, points.first());
        for (const QVariant &point : points) at(LOK_MOUSEEVENT_MOUSEMOVE, point);
        at(LOK_MOUSEEVENT_MOUSEBUTTONUP, points.last());
    }
}

void DocumentView::timerEvent(QTimerEvent *event)
{
    if (event->timerId() == m_settling.timerId()) {
        m_settling.stop();
        settle();
    } else if (event->timerId() == m_areaDue.timerId()) {
        m_areaDue.stop();
        sendVisibleArea();
    } else if (event->timerId() == m_primaryDue.timerId()) {
        m_primaryDue.stop();
        sharePrimary();
    } else if (event->timerId() == m_autoScroll.timerId()) {
        // The further outside the pointer is, the faster it goes.
        const QPointF at = mirrored(m_pointerAt);
        const qreal x = at.x() < 0 ? at.x() : std::max(0.0, at.x() - width());
        const qreal y = at.y() < 0 ? at.y() : std::max(0.0, at.y() - height());
        if (x == 0 && y == 0) return;
        scrollBy(x / 4, y / 4, false);
        m_moveDue = true;
        polish();
    } else {
        QQuickItem::timerEvent(event);
    }
}

// What LibreOffice says.

void DocumentView::onCallback(int type, const QString &payload)
{
    if (sheet()) onSheetCallback(type, payload);
    switch (type) {
    case LOK_CALLBACK_INVALIDATE_TILES: invalidate(payload); return;
    // Its colours, or what else it shows by, changed.
    case LOK_CALLBACK_VIEW_RENDER_STATE: invalidate(QStringLiteral("EMPTY")); return;
    case LOK_CALLBACK_INVALIDATE_VISIBLE_CURSOR: {
        const QString place = payload.startsWith(QLatin1Char('{')) ? QJsonDocument::fromJson(payload.toUtf8()).object().value(QLatin1String("rectangle")).toString() : payload;
        const QRect caret = inCell(rectangle(place));
        const bool moved = caret != m_caret;
        m_caret = caret;
        if (moved && m_following && m_caretVisible) show(m_caret);
        updateInputMethod(Qt::ImCursorRectangle);
        break;
    }
    case LOK_CALLBACK_CURSOR_VISIBLE:
        m_caretVisible = payload == QLatin1String("true");
        if (m_caretVisible && m_following && !m_caret.isNull()) show(m_caret);
        break;
    case LOK_CALLBACK_CELL_CURSOR:
    case LOK_CALLBACK_CELL_AUTO_FILL_AREA:
    case LOK_CALLBACK_REFERENCE_MARKS: break;
    case LOK_CALLBACK_TEXT_SELECTION:
        m_selection.clear();
        if (std::exchange(m_cellsNext, false)) {
            if (!m_cells.isEmpty()) m_primaryDue.start(250, this);
            break;
        }
        for (const QString &part : payload.split(QLatin1Char(';'), Qt::SkipEmptyParts))
            if (const QRect r = inCell(rectangle(part)); !r.isEmpty()) m_selection << r;
        if (!m_selection.isEmpty()) m_primaryDue.start(250, this);
        break;
    case LOK_CALLBACK_GRAPHIC_SELECTION: {
        m_object.clear();
        m_objectRect = QRect();
        QRect area = rectangle(payload);
        if (area.isNull()) break;
        // A line across or down is as thin as nothing.
        area.setSize(area.size().expandedTo(QSize(1, 1)));
        m_objectRect = area;
        const qsizetype more = payload.indexOf(QLatin1Char('{'));
        const QVariantMap said = more < 0 ? QVariantMap() : QJsonDocument::fromJson(payload.mid(more).toUtf8()).object().toVariantMap();
        m_object = said;
        m_object.insert(QStringLiteral("angle"), payload.left(more).section(QLatin1Char(','), 4, 4).trimmed().toDouble() / 100);
        QVariantList handles;
        const QVariantMap kinds = said.value(QStringLiteral("handles")).toMap().value(QStringLiteral("kinds")).toMap();
        for (auto kind = kinds.begin(); kind != kinds.end(); ++kind) {
            const QVariantMap numbered = kind->toMap();
            for (auto number = numbered.begin(); number != numbered.end(); ++number) {
                for (const QVariant &one : number->toList()) {
                    const QVariantMap map = one.toMap(), point = map.value(QStringLiteral("point")).toMap();
                    handles << QVariantMap{{QStringLiteral("kind"), kind.key()}, {QStringLiteral("number"), number.key().toInt()},
                                           {QStringLiteral("id"), map.value(QStringLiteral("id"))}, {QStringLiteral("pointer"), map.value(QStringLiteral("pointer"))},
                                           {QStringLiteral("at"), QPoint(point.value(QStringLiteral("x")).toInt(), point.value(QStringLiteral("y")).toInt())}};
                }
            }
        }
        m_object.insert(QStringLiteral("handles"), handles);
        break;
    }
    case LOK_CALLBACK_SEARCH_RESULT_SELECTION: {
        if (sheet()) break;
        // What was found comes in view, and not behind the bar it was looked for in.
        const QJsonArray found = QJsonDocument::fromJson(payload.toUtf8()).object().value(QLatin1String("searchResultSelection")).toArray();
        QRect place = rectangle(found.first().toObject().value(QLatin1String("rectangles")).toString().section(QLatin1Char(';'), 0, 0));
        if (place.isEmpty()) break;
        place.setTop(place.top() - qRound(60 / scale()));
        show(place);
        break;
    }
    case LOK_CALLBACK_MOUSE_POINTER: setPointer(payload); return;
    default: return;
    }
    update();
    Q_EMIT placed();
}

void DocumentView::setPointer(const QString &name)
{
    if (m_panning) return;
    static const QHash<QString, Qt::CursorShape> shapes{
        {QStringLiteral("text"), Qt::IBeamCursor}, {QStringLiteral("default"), Qt::ArrowCursor}, {QStringLiteral("pointer"), Qt::PointingHandCursor},
        {QStringLiteral("move"), Qt::SizeAllCursor}, {QStringLiteral("all-scroll"), Qt::SizeAllCursor}, {QStringLiteral("crosshair"), Qt::CrossCursor},
        {QStringLiteral("cell"), Qt::ArrowCursor}, {QStringLiteral("wait"), Qt::WaitCursor}, {QStringLiteral("help"), Qt::WhatsThisCursor},
        {QStringLiteral("not-allowed"), Qt::ForbiddenCursor}, {QStringLiteral("grab"), Qt::OpenHandCursor}, {QStringLiteral("grabbing"), Qt::ClosedHandCursor},
        {QStringLiteral("n-resize"), Qt::SizeVerCursor}, {QStringLiteral("s-resize"), Qt::SizeVerCursor}, {QStringLiteral("ns-resize"), Qt::SizeVerCursor},
        {QStringLiteral("e-resize"), Qt::SizeHorCursor}, {QStringLiteral("w-resize"), Qt::SizeHorCursor}, {QStringLiteral("ew-resize"), Qt::SizeHorCursor},
        {QStringLiteral("ne-resize"), Qt::SizeBDiagCursor}, {QStringLiteral("sw-resize"), Qt::SizeBDiagCursor}, {QStringLiteral("nesw-resize"), Qt::SizeBDiagCursor},
        {QStringLiteral("nw-resize"), Qt::SizeFDiagCursor}, {QStringLiteral("se-resize"), Qt::SizeFDiagCursor}, {QStringLiteral("nwse-resize"), Qt::SizeFDiagCursor},
        {QStringLiteral("col-resize"), Qt::SplitHCursor}, {QStringLiteral("row-resize"), Qt::SplitVCursor}, {QStringLiteral("copy"), Qt::DragCopyCursor}};
    setCursor(shapes.value(name, sheet() ? Qt::ArrowCursor : Qt::IBeamCursor));
}

// The pointer.

void DocumentView::sendMouse(int type, const QPointF &position, int clicks, int buttons, Qt::KeyboardModifiers modifiers)
{
    if (!m_document) return;
    QPoint at = toDocument(position);
    if (sheet() && (type == LOK_MOUSEEVENT_MOUSEBUTTONDOWN || !buttons)) at = besideFill(at);
    m_document->send({Protocol::Mouse, 0, type, at.x(), at.y(), clicks, buttons, LokKeys::modifiers(modifiers)});
}

// Just outside of the cell, which can have a button in that corner.
void DocumentView::pressFill(int clicks)
{
    const QPoint at = m_fillArea.center() + QPoint(m_fillArea.width(), m_fillArea.height()) / 4;
    m_document->send({Protocol::Mouse, 0, LOK_MOUSEEVENT_MOUSEBUTTONDOWN, at.x(), at.y(), clicks, m_pressed, LokKeys::modifiers(m_pointerModifiers)});
    // A double click has filled: it would again as the button is released.
    if (clicks == 2) m_document->send({Protocol::Mouse, 0, LOK_MOUSEEVENT_MOUSEBUTTONUP, at.x(), at.y(), clicks, 0, 0});
}

void DocumentView::sendMove()
{
    m_moveDue = false;
    if (m_onFill) {
        if ((m_pointerAt - m_pressedAt).manhattanLength() < QGuiApplication::styleHints()->startDragDistance()) return;
        m_onFill = false;
        pressFill(1);
    }
    sendMouse(LOK_MOUSEEVENT_MOUSEMOVE, m_pointerAt, 1, m_pressed, m_pointerModifiers);
}

int DocumentView::handleAt(const QPointF &position) const
{
    const QVariantList handles = object().value(QStringLiteral("handles")).toList();
    for (qsizetype i = handles.size(); i-- > 0;) {
        const QPointF apart = handles.at(i).toMap().value(QStringLiteral("point")).toPointF() - position;
        if (std::hypot(apart.x(), apart.y()) <= handleReach) return int(i);
    }
    return -1;
}

void DocumentView::mousePressEvent(QMouseEvent *event)
{
    forceActiveFocus(Qt::MouseFocusReason);
    m_scrolling.stop();
    m_pressedAt = m_pointerAt = event->position();
    m_pointerModifiers = event->modifiers();
    if (event->button() == Qt::RightButton) m_menuAt = m_pressedAt;
    if (m_panning && event->button() == Qt::LeftButton) {
        m_panningNow = true;
        setCursor(Qt::ClosedHandCursor);
        return;
    }
    if (event->button() == Qt::MiddleButton) return;
    // Qt counts to two.
    if (event->type() == QEvent::MouseButtonDblClick) m_clicks = 2;
    else if (m_clicks >= 2 && m_sinceClick.isValid() && m_sinceClick.elapsed() < QGuiApplication::styleHints()->mouseDoubleClickInterval()) ++m_clicks;
    else m_clicks = 1;
    m_sinceClick.start();
    m_following = false;
    m_pressed = LokKeys::buttons(event->button());
    if (m_opensObject && m_clicks == 2 && event->button() == Qt::LeftButton && toView(m_objectRect).contains(event->position())) {
        m_clicks = m_pressed = 0;
        Q_EMIT objectOpened();
        return;
    }
    if (event->button() == Qt::LeftButton && m_clicks == 1 && !m_object.isEmpty() && !m_readOnly) {
        m_draggingHandle = handleAt(event->position());
        if (m_draggingHandle >= 0) {
            m_draggingObject = true;
            const QPoint at = m_object.value(QStringLiteral("handles")).toList().at(m_draggingHandle).toMap().value(QStringLiteral("at")).toPoint();
            m_document->send({Protocol::SelectGraphic, LOK_SETGRAPHICSELECTION_START, at.x(), at.y()});
            return;
        }
        const QRectF whole = reached(toView(m_objectRect));
        // A table is dragged by its edge: over its cells, they are selected.
        const bool cells = m_document->context() == QLatin1String("Table") && whole.adjusted(4, 4, -4, -4).contains(event->position());
        m_draggingObject = whole.contains(event->position()) && !m_caretVisible && !cells;
    }
    // LibreOffice would fill from wherever it filled last when the pointer does not move: it hears of it once it does.
    m_onFill = event->button() == Qt::LeftButton && fillHandleAt(event->position());
    if (!m_onFill) sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, event->position(), m_clicks, m_pressed, event->modifiers());
    else if (m_clicks == 2) pressFill(2);
    m_autoScroll.start(30, this);
}

void DocumentView::mouseDoubleClickEvent(QMouseEvent *event)
{
    mousePressEvent(event);
}

void DocumentView::mouseMoveEvent(QMouseEvent *event)
{
    const QPointF before = m_pointerAt;
    m_pointerAt = event->position();
    m_pointerModifiers = event->modifiers();
    if (m_panningNow) {
        const QPointF by = before - m_pointerAt;
        scrollBy(by.x(), by.y(), false);
        return;
    }
    if (m_draggingObject && (m_pointerAt - m_pressedAt).manhattanLength() >= QGuiApplication::styleHints()->startDragDistance()) {
        const QRectF now = toView(m_objectRect);
        if (m_draggingHandle < 0) {
            m_dragged = now.translated(m_pointerAt - m_pressedAt);
        } else {
            const QVariantMap handle = m_object.value(QStringLiteral("handles")).toList().at(m_draggingHandle).toMap();
            const int number = handle.value(QStringLiteral("kind")) == QLatin1String("rectangle") ? handle.value(QStringLiteral("number")).toInt() : 0;
            QRectF to = now;
            // LibreOffice numbers them from the top left, along the rows, the middle left out.
            if (number == 1 || number == 4 || number == 6) to.setLeft(m_pointerAt.x());
            if (number == 3 || number == 5 || number == 8) to.setRight(m_pointerAt.x());
            if (number >= 1 && number <= 3) to.setTop(m_pointerAt.y());
            if (number >= 6 && number <= 8) to.setBottom(m_pointerAt.y());
            m_dragged = to.normalized();
        }
        update();
        Q_EMIT placed();
    }
    if (m_draggingHandle >= 0) return;
    m_moveDue = true;
    polish();
}

void DocumentView::mouseReleaseEvent(QMouseEvent *event)
{
    m_autoScroll.stop();
    if (m_panningNow) {
        m_panningNow = false;
        setCursor(Qt::OpenHandCursor);
        return;
    }
    if (event->button() == Qt::MiddleButton) {
        if (m_readOnly || !QGuiApplication::clipboard()->supportsSelection()) return;
        sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, event->position(), 1, 1, {});
        sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONUP, event->position(), 1, 1, {});
        ClipboardBridge::insert(m_document, QGuiApplication::clipboard()->mimeData(QClipboard::Selection), false);
        return;
    }
    if (m_moveDue) sendMove();
    if (m_draggingHandle >= 0) {
        const QPoint at = toDocument(event->position());
        const bool moved = !m_dragged.isEmpty();
        const QPoint from = m_object.value(QStringLiteral("handles")).toList().at(m_draggingHandle).toMap().value(QStringLiteral("at")).toPoint();
        m_document->send({Protocol::SelectGraphic, LOK_SETGRAPHICSELECTION_END, moved ? at.x() : from.x(), moved ? at.y() : from.y()});
    } else if (m_pressed && !m_onFill) {
        sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONUP, event->position(), m_clicks, m_pressed, event->modifiers());
    }
    m_pressed = 0;
    m_onFill = false;
    m_draggingHandle = -1;
    m_draggingObject = false;
    m_dragged = QRectF();
    update();
    Q_EMIT placed();
    if (!m_selection.isEmpty() || !m_cells.isEmpty()) Q_EMIT selectionDone();
}

void DocumentView::mouseUngrabEvent()
{
    m_autoScroll.stop();
    m_pressed = 0;
    m_draggingObject = m_panningNow = m_onFill = false;
    m_draggingHandle = -1;
    m_dragged = QRectF();
    Q_EMIT placed();
}

void DocumentView::hoverMoveEvent(QHoverEvent *event)
{
    m_pointerAt = event->position();
    m_pointerModifiers = event->modifiers();
    if (const int handle = handleAt(m_pointerAt); handle >= 0) {
        setPointer(m_object.value(QStringLiteral("handles")).toList().at(handle).toMap().value(QStringLiteral("pointer")).toString());
        return;
    }
    if (fillHandleAt(m_pointerAt)) {
        setPointer(QStringLiteral("crosshair"));
        return;
    }
    // Qt says it again after every frame, and asking makes a frame.
    const QPoint at = toDocument(m_pointerAt);
    if (at == m_hovered) return;
    m_hovered = at;
    // It answers with the shape of the pointer there.
    m_moveDue = true;
    polish();
}

void DocumentView::wheelEvent(QWheelEvent *event)
{
    const QPointF turned = event->angleDelta();
    m_following = m_showDue = false;
    if (event->modifiers() & Qt::ControlModifier) {
        zoomAt(m_zoom * std::pow(1.1, turned.y() / 120), event->position());
        return;
    }
    const bool sideways = event->modifiers() & Qt::ShiftModifier;
    const bool mirrored = m_sheet->mirrored() && sheet();
    if (m_scroller && (event->phase() != Qt::NoScrollPhase || !event->pixelDelta().isNull())) {
        const auto turn = [&](QPoint by) {
            if (sideways && by.x() == 0) by = by.transposed();
            return mirrored ? QPoint(-by.x(), by.y()) : by;
        };
        QWheelEvent held(event->position(), event->globalPosition(), turn(event->pixelDelta()), turn(event->angleDelta()), event->buttons(), event->modifiers(), event->phase(), event->inverted(), event->source(), event->pointingDevice());
        held.setTimestamp(event->timestamp());
        QCoreApplication::sendEvent(m_scroller, &held);
        return;
    }
    QPointF by = -turned / 120 * QGuiApplication::styleHints()->wheelScrollLines() * 24;
    if (sideways && by.x() == 0) by = by.transposed();
    if (mirrored) by.setX(-by.x());
    scrollBy(by.x(), by.y(), m_smoothScrolling);
}

void DocumentView::sharePrimary()
{
    if (!m_document || m_pressed || !QGuiApplication::clipboard()->supportsSelection()) return;
    m_document->ask({Protocol::SelectedText, QStringLiteral("text/plain;charset=utf-8")}, [](const QCborValue &answer) {
        if (const QString text = answer.toString(); !text.isEmpty()) QGuiApplication::clipboard()->setText(text, QClipboard::Selection);
    });
}

// The keyboard.

bool DocumentView::event(QEvent *event)
{
    if (event->type() == QEvent::ShortcutOverride) {
        // What is typed is typed, whatever the window would do with that key.
        auto *key = static_cast<QKeyEvent *>(event);
        const Qt::KeyboardModifiers held = key->modifiers() & ~(Qt::ShiftModifier | Qt::KeypadModifier | Qt::GroupSwitchModifier);
        const bool moves = LokKeys::key(key->key()) >= 1024 && LokKeys::key(key->key()) <= 1286 && key->key() != Qt::Key_Escape;
        if ((!held && !key->text().isEmpty() && key->text().at(0).isPrint()) || (!held && moves) || (held == Qt::ControlModifier && moves && key->key() < Qt::Key_F1 && key->key() != Qt::Key_Tab && key->key() != Qt::Key_PageUp && key->key() != Qt::Key_PageDown)) {
            event->accept();
            return true;
        }
    }
    return QQuickItem::event(event);
}

void DocumentView::sendKey(QKeyEvent *event, int type)
{
    if (!m_document || m_document->status() != OfficeDocument::Ready) return;
    const int held = LokKeys::modifiers(event->modifiers());
    const int code = LokKeys::key(event->key());
    const QString text = event->text();
    int character = 0;
    if (code == 1280) character = 13;
    else if (code == 1282) character = 9;
    else if (code == 1283) character = 8;
    else if (code == 1286) character = 127;
    else if (code == 1281) character = 27;
    else if (!(held & 0x2000) && !text.isEmpty() && text.at(0).isPrint()) {
        if (text.size() > 1) {
            if (type == LOK_KEYEVENT_KEYINPUT) {
                m_document->send({Protocol::TextInput, 0, LOK_EXT_TEXTINPUT, text});
                m_document->send({Protocol::TextInput, 0, LOK_EXT_TEXTINPUT_END, QString()});
            }
            return;
        }
        character = text.at(0).unicode();
    }
    if (!character && !code) return;
    // A character made with Shift is that character already.
    m_document->send({Protocol::Key, 0, type, character, code | (character >= 32 && character != 127 ? held & ~0x1000 : held)});
}

// LibreOffice gives a menu to a click only: one on what is selected, or where the caret is.
void DocumentView::askMenu()
{
    const QRectF held = !m_object.isEmpty() ? toView(m_objectRect) : m_caretVisible ? caret() : cell();
    // A caret has no width.
    const QRectF seen = held.adjusted(0, 0, 1, 1) & QRectF(0, 0, width(), height());
    if (held.isNull() || seen.isEmpty()) return;
    m_menuAt = m_object.isEmpty() ? seen.bottomLeft() : seen.center();
    for (const int type : {LOK_MOUSEEVENT_MOUSEBUTTONDOWN, LOK_MOUSEEVENT_MOUSEBUTTONUP}) sendMouse(type, seen.center(), 1, LokKeys::buttons(Qt::RightButton), {});
}

void DocumentView::keyPressEvent(QKeyEvent *event)
{
    if (m_readOnly && !(event->key() >= Qt::Key_Home && event->key() <= Qt::Key_PageDown)) {
        event->ignore();
        return;
    }
    switch (event->key()) {
    case Qt::Key_Shift: case Qt::Key_Control: case Qt::Key_Alt: case Qt::Key_AltGr: case Qt::Key_Meta: case Qt::Key_CapsLock: case Qt::Key_NumLock:
        event->ignore();
        return;
    }
    m_following = true;
    if (event->key() == Qt::Key_Menu || event->keyCombination() == (Qt::ShiftModifier | Qt::Key_F10)) return askMenu();
    // Its own keys for these would leave what scripts did (see Engine).
    if (event->matches(QKeySequence::Undo)) return m_document->run(QStringLiteral("Undo"));
    if (event->matches(QKeySequence::Redo) || event->keyCombination() == (Qt::ControlModifier | Qt::Key_Y)) return m_document->run(QStringLiteral("Redo"));
    sendKey(event, LOK_KEYEVENT_KEYINPUT);
    if (event->key() == Qt::Key_Escape) Q_EMIT escapePressed();
}

void DocumentView::keyReleaseEvent(QKeyEvent *event)
{
    if (event->isAutoRepeat() || m_readOnly) return;
    sendKey(event, LOK_KEYEVENT_KEYUP);
}

void DocumentView::inputMethodEvent(QInputMethodEvent *event)
{
    if (!m_document || m_readOnly) return;
    m_following = true;
    if (event->replacementLength() > 0) {
        const int before = -event->replacementStart();
        m_document->send({Protocol::RemoveText, 0, std::max(0, before), std::max(0, event->replacementLength() - before)});
    }
    if (!event->commitString().isEmpty()) {
        m_document->send({Protocol::TextInput, 0, LOK_EXT_TEXTINPUT, event->commitString()});
        m_document->send({Protocol::TextInput, 0, LOK_EXT_TEXTINPUT_END, QString()});
        m_composing = false;
    }
    if (!event->preeditString().isEmpty() || m_composing) {
        m_document->send({Protocol::TextInput, 0, LOK_EXT_TEXTINPUT, event->preeditString()});
        m_composing = !event->preeditString().isEmpty();
        if (!m_composing) m_document->send({Protocol::TextInput, 0, LOK_EXT_TEXTINPUT_END, QString()});
    }
    event->accept();
}

QVariant DocumentView::inputMethodQuery(Qt::InputMethodQuery query) const
{
    switch (query) {
    case Qt::ImEnabled: return !m_readOnly && m_document && m_document->status() == OfficeDocument::Ready;
    case Qt::ImCursorRectangle: return caret();
    case Qt::ImHints: return int(Qt::ImhNone);
    default: return QQuickItem::inputMethodQuery(query);
    }
}

void DocumentView::focusInEvent(QFocusEvent *event)
{
    QQuickItem::focusInEvent(event);
    updateInputMethod(Qt::ImEnabled | Qt::ImCursorRectangle);
    Q_EMIT placed();
}

// Things dropped.

void DocumentView::dragEnterEvent(QDragEnterEvent *event)
{
    if (!m_readOnly && (event->mimeData()->hasUrls() || event->mimeData()->hasText() || event->mimeData()->hasHtml() || event->mimeData()->hasImage())) event->acceptProposedAction();
    else event->ignore();
}

void DocumentView::dragMoveEvent(QDragMoveEvent *event)
{
    event->acceptProposedAction();
}

void DocumentView::dropEvent(QDropEvent *event)
{
    if (!m_document) return;
    const QPoint at = toDocument(event->position());
    if (event->mimeData()->hasUrls()) {
        QList<QUrl> images, files;
        for (const QUrl &url : event->mimeData()->urls())
            (url.isLocalFile() && (!QImageReader::imageFormat(url.toLocalFile()).isEmpty() || url.path().endsWith(QLatin1String(".svg"), Qt::CaseInsensitive)) ? images : files) << url;
        if (!images.isEmpty()) Q_EMIT imagesDropped(images, at);
        if (!files.isEmpty()) Q_EMIT filesDropped(files);
        event->acceptProposedAction();
        return;
    }
    sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, event->position(), 1, 1, {});
    sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONUP, event->position(), 1, 1, {});
    if (ClipboardBridge::insert(m_document, event->mimeData())) event->acceptProposedAction();
    forceActiveFocus(Qt::OtherFocusReason);
}
