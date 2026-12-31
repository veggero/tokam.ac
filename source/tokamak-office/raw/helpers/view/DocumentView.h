// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "OfficeDocument.h"
#include "Protocol.h"
#include "calc/SheetGeometry.h"

#include <QBasicTimer>
#include <QColor>
#include <QElapsedTimer>
#include <QImage>
#include <QQuickItem>
#include <QVariantAnimation>

// The document on screen: its tiles, scrolled and zoomed, and what the pointer
// and the keyboard do to it. What moves over it (the caret, the cell cursor, the
// handles of a picture) is given in the item's own coordinates, for QML to draw.
class DocumentView : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    // 1 is the size it is printed at.
    Q_PROPERTY(qreal zoom READ zoom WRITE setZoom NOTIFY zoomChanged)
    Q_PROPERTY(Fit fit READ fit WRITE setFit NOTIFY fitChanged)
    Q_PROPERTY(Layout layout READ layout WRITE setLayout NOTIFY layoutChanged)
    Q_PROPERTY(qreal scrollX READ scrollX WRITE setScrollX NOTIFY scrolled)
    Q_PROPERTY(qreal scrollY READ scrollY WRITE setScrollY NOTIFY scrolled)
    Q_PROPERTY(qreal contentWidth READ contentWidth NOTIFY scrolled)
    Q_PROPERTY(qreal contentHeight READ contentHeight NOTIFY scrolled)
    // Room left around the pages.
    Q_PROPERTY(qreal margin MEMBER m_margin WRITE setMargin NOTIFY marginChanged)
    // The room the rows and columns that stay in place take, and all the sheet has.
    Q_PROPERTY(QSizeF frozen READ frozen NOTIFY scrolled)
    // A sheet's columns and rows; the ones of the cell the cursor is on, and of each range selected.
    Q_PROPERTY(SheetGeometry *sheet READ sheetGeometry CONSTANT)
    Q_PROPERTY(QRect cursorCells READ cursorCells NOTIFY placed)
    Q_PROPERTY(QList<QRect> selectedCells READ selectedCells NOTIFY placed)
    // The ranges last copied, with a dashed frame.
    Q_PROPERTY(QList<QRect> copiedCells MEMBER m_copied WRITE setCopiedCells NOTIFY copiedCellsChanged)
    // What the formula being written refers to on this sheet: [{ range, color }].
    Q_PROPERTY(QVariantList references READ references NOTIFY placed)
    // A formula is being written: what is clicked goes into it.
    Q_PROPERTY(bool writingFormula MEMBER m_writingFormula NOTIFY writingFormulaChanged)
    // The frame of what is selected.
    Q_PROPERTY(QColor accentColor MEMBER m_accentColor NOTIFY selectionColorChanged)
    Q_PROPERTY(QColor selectionColor MEMBER m_selectionColor NOTIFY selectionColorChanged)
    Q_PROPERTY(QRectF caret READ caret NOTIFY placed)
    // The same in the document, wherever that is shown.
    Q_PROPERTY(QRect caretPlace READ caretPlace NOTIFY placed)
    Q_PROPERTY(bool caretVisible READ caretVisible NOTIFY placed)
    Q_PROPERTY(QRectF cell READ cell NOTIFY placed)
    // All of what is selected, and each piece of it.
    Q_PROPERTY(QRectF selection READ selection NOTIFY placed)
    // The rectangles of the pages in sight, with their numbers from 0: [{ page, rect }].
    Q_PROPERTY(QVariantList pages READ pages NOTIFY placed)
    // The page the view is on, from 0.
    Q_PROPERTY(int page READ page NOTIFY placed)
    // The selected object: { rect, angle, handles: [{ kind, id, point }] …}, empty when none.
    Q_PROPERTY(QVariantMap object READ object NOTIFY placed)
    // While an object is dragged: where it would go.
    Q_PROPERTY(QRectF dragged READ dragged NOTIFY placed)
    // While one of its handles is, but those that size it: { index, to, glue }, or empty. `glue` is where a connector can hold the object under the pointer.
    Q_PROPERTY(QVariantMap pulled READ pulled NOTIFY placed)
    // Where a menu was asked for last.
    Q_PROPERTY(QPointF menuAt READ menuAt NOTIFY placed)
    Q_PROPERTY(bool readOnly MEMBER m_readOnly NOTIFY readOnlyChanged)
    // What is selected is opened by the window, not in LibreOffice's way: a double-click on it only says so.
    Q_PROPERTY(bool opensObject MEMBER m_opensObject NOTIFY opensObjectChanged)
    // Whether the wheel glides from place to place.
    Q_PROPERTY(bool smoothScrolling MEMBER m_smoothScrolling NOTIFY smoothScrollingChanged)
    // What a touchpad's scrolling goes to, which says where to by scrollX and scrollY.
    Q_PROPERTY(QQuickItem *scroller MEMBER m_scroller)
    // How far there is to scroll: a sheet goes on past what is used of it.
    Q_PROPERTY(QSizeF room READ room NOTIFY scrolled)
    Q_PROPERTY(bool panning READ panning WRITE setPanning NOTIFY panningChanged)

public:
    // Automatic: as it is, smaller where the view is too narrow for it.
    enum Fit { NoFit, FitWidth, FitPage, Automatic };
    Q_ENUM(Fit)
    enum Layout { SinglePage, FacingPages };
    Q_ENUM(Layout)

    explicit DocumentView(QQuickItem *parent = nullptr);
    ~DocumentView() override;

    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    qreal zoom() const { return m_zoom; }
    void setZoom(qreal zoom);
    Fit fit() const { return m_fit; }
    void setFit(Fit fit);
    Layout layout() const { return m_layout; }
    void setLayout(Layout layout);
    qreal scrollX() const { return m_scroll.x(); }
    qreal scrollY() const { return m_scroll.y(); }
    void setScrollX(qreal x);
    void setScrollY(qreal y);
    qreal contentWidth() const { return m_content.width(); }
    qreal contentHeight() const { return m_content.height(); }
    QSizeF room() const { return sheet() ? m_whole : m_content; }
    void setMargin(qreal margin);
    QSizeF frozen() const { return m_frozen * scale(); }
    SheetGeometry *sheetGeometry() const { return m_sheet; }
    QRect cursorCells() const { return m_cursor; }
    QList<QRect> selectedCells() const { return m_cells; }
    void setCopiedCells(const QList<QRect> &cells);
    QVariantList references() const;
    bool writingFormula() const { return m_writingFormula; }
    bool readOnly() const { return m_readOnly; }
    QRectF caret() const;
    QRect caretPlace() const { return m_caret; }
    bool caretVisible() const { return m_caretVisible && m_caret.height() > 0; }
    QRectF cell() const;
    QRectF selection() const;
    QVariantList pages() const;
    int page() const;
    QVariantMap object() const;
    QRectF dragged() const { return m_dragged; }
    QVariantMap pulled() const;
    QPointF menuAt() const { return m_menuAt; }
    bool panning() const { return m_panning; }
    void setPanning(bool panning);

    // Twips to the item's coordinates and back.
    Q_INVOKABLE QRectF toView(const QRect &rectangle) const;
    Q_INVOKABLE QPoint toDocument(const QPointF &point) const;
    // Pixels of the item for a twip.
    Q_INVOKABLE qreal scale() const;
    // Zooms with the point of the item under the pointer staying where it is.
    Q_INVOKABLE void zoomAt(qreal zoom, const QPointF &point);
    // Scrolls just enough to show it, or puts its top at the top.
    Q_INVOKABLE void show(const QRect &rectangle, bool atTop = false);
    Q_INVOKABLE void showPage(int page);
    Q_INVOKABLE void showCaret();
    // drawn() once all that is seen now is there.
    Q_INVOKABLE void tellWhenDrawn();
    // For a sheet: from its cells to the item's coordinates and back. A range over the part that stays and the part that scrolls is what is seen of it.
    Q_INVOKABLE QRectF cellsToView(const QRect &cells) const;
    Q_INVOKABLE QPoint cellAt(const QPointF &point) const;
    Q_INVOKABLE void showCells(const QRect &cells);
    // Where a column (or a row) begins across the item, before any mirroring.
    qreal edgeOf(bool vertical, int index) const;
    int indexAt(bool vertical, qreal at) const;
    // The pixels of the screen for a twip.
    double factor() const { return Protocol::tileSize / double(levelFor(m_zoom)); }
    Q_INVOKABLE void scrollBy(qreal x, qreal y, bool animated = true);
    // LibreOffice puts what it is asked for next around this point of the document, as if it were the middle of what is seen.
    Q_INVOKABLE void centreNextOn(const QPoint &point);
    // Draws with the tool LibreOffice has at hand: each stroke a press at its first point, moves through the others, a release at the
    // last. `twice` makes the last one a double-click, which ends a polygon.
    Q_INVOKABLE void draw(const QVariantList &strokes, bool twice = false);

Q_SIGNALS:
    void documentChanged();
    void zoomChanged();
    void fitChanged();
    void layoutChanged();
    void marginChanged();
    void copiedCellsChanged();
    void writingFormulaChanged();
    void selectionColorChanged();
    void readOnlyChanged();
    void opensObjectChanged();
    void objectOpened();
    void smoothScrollingChanged();
    void panningChanged();
    void scrolled();
    void placed();
    void selectionDone();
    void drawn();
    // Keys LibreOffice is not given, for the window to use.
    void escapePressed();
    void imagesDropped(const QList<QUrl> &images, const QPoint &at);
    void filesDropped(const QList<QUrl> &files);

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void updatePolish() override;
    void geometryChange(const QRectF &geometry, const QRectF &old) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;
    void timerEvent(QTimerEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseDoubleClickEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void wheelEvent(QWheelEvent *event) override;
    bool event(QEvent *event) override;
    void keyPressEvent(QKeyEvent *event) override;
    void keyReleaseEvent(QKeyEvent *event) override;
    void inputMethodEvent(QInputMethodEvent *event) override;
    QVariant inputMethodQuery(Qt::InputMethodQuery query) const override;
    void dragEnterEvent(QDragEnterEvent *event) override;
    void dragMoveEvent(QDragMoveEvent *event) override;
    void dropEvent(QDropEvent *event) override;
    void focusInEvent(QFocusEvent *event) override;

private:
    struct Key {
        int part, mode, level, x, y;
        bool operator==(const Key &o) const { return part == o.part && mode == o.mode && level == o.level && x == o.x && y == o.y; }
        friend size_t qHash(const Key &k, size_t seed = 0) { return qHashMulti(seed, k.part, k.mode, k.level, k.x, k.y); }
    };
    struct Tile {
        // Waiting to become a texture.
        QImage image;
        bool drawn = false; // there is something to show, here or as a texture
        bool current = false; // and it is what the document looks like now
        qint64 asked = 0; // the stamp of the request on its way
        quint64 used = 0;
    };
    // A part of the document and where it is: all of it, or a page, or one of the panes of a frozen sheet.
    struct Piece {
        QRectF source; // twips
        QPointF target; // the content's coordinates
        bool heldX = false, heldY = false;
    };
    class Scene;

    int levelFor(qreal zoom) const;
    qreal ratio() const;
    void relayout();
    void clampScroll();
    void applyFit();
    void settle();
    QPointF pieceOffset(const Piece &piece) const;
    QRectF pieceInView(const Piece &piece) const;
    const Piece *pieceAt(const QPointF &point) const;
    const Piece *pieceOf(const QRectF &rectangle) const;
    QRectF map(const QRectF &twips) const;
    // From left to right to right to left, for a sheet that is; and back.
    QRectF mirrored(const QRectF &area) const;
    QPointF mirrored(const QPointF &point) const;
    QList<Key> tilesIn(const Piece &piece, int level, qreal around) const;
    void request();
    void onTile(int slot, qint64 stamp);
    void onCallback(int type, const QString &payload);
    void invalidate(const QString &payload);
    void changed();
    void sendVisibleArea();
    void askMenu();
    void sendMouse(int type, const QPointF &position, int clicks, int buttons, Qt::KeyboardModifiers modifiers);
    void sendMove();
    void sendKey(QKeyEvent *event, int type);
    int handleAt(const QPointF &position) const;
    void setPointer(const QString &name);
    void sharePrimary();
    bool sheet() const;
    void relayoutSheet();
    void fitContentToScroll();
    void readCells();
    void takeCursor();
    QRect cellsOf(const QRect &twips) const;
    QRect inCell(const QRect &twips) const;
    QRectF cellsIn(const Piece &piece, const QRect &cells) const;
    QPointF gridPlace(const QPointF &point) const;
    void onSheetCallback(int type, const QString &payload);
    void sheetPartChanged();
    QPointF fillCorner() const;
    bool fillHandleAt(const QPointF &position) const;
    void pressFill(int clicks);
    QPoint besideFill(QPoint at) const;
    void paintMarks(QSGNode *parent, const Piece &piece) const;

    QPointer<OfficeDocument> m_document;
    qreal m_zoom = 1;
    Fit m_fit = NoFit;
    Layout m_layout = SinglePage;
    qreal m_margin = 0;
    QSizeF m_frozen; // twips
    QPointF m_scroll;
    QSizeF m_content;
    QList<Piece> m_pieces;

    // How many twips a tile is wide, once zooming has ended.
    int m_level = 0;
    QBasicTimer m_settling;
    QHash<Key, Tile> m_tiles;
    QHash<int, Key> m_slots;
    QList<int> m_freeSlots;
    qint64 m_stamp = 0;
    quint64 m_frame = 0;
    bool m_lostTextures = false;
    bool m_tellingDrawn = false;

    QRect m_caret;
    bool m_caretVisible = false;
    QRect m_cell;
    QList<QRect> m_selection;
    QColor m_selectionColor = QColor(61, 174, 233, 80);
    QVariantMap m_object;
    QRect m_objectRect;
    QRectF m_dragged;
    bool m_readOnly = false;
    bool m_opensObject = false;

    // Set by typing and commands, cleared by scrolling away: the view goes where the caret goes.
    bool m_following = false;
    bool m_smoothScrolling = true;
    QPointer<QQuickItem> m_scroller;
    int m_pressed = 0;
    int m_clicks = 0;
    QPointF m_pressedAt;
    QPointF m_menuAt;
    QPointF m_pointerAt;
    QPoint m_hovered{-1, -1};
    Qt::KeyboardModifiers m_pointerModifiers;
    bool m_moveDue = false;
    bool m_draggingObject = false;
    int m_draggingHandle = -1;
    bool m_panning = false;
    bool m_panningNow = false;
    QBasicTimer m_autoScroll;
    QBasicTimer m_areaDue;
    QBasicTimer m_primaryDue;
    QElapsedTimer m_sinceClick;
    QVariantAnimation m_scrolling;
    bool m_composing = false;

    // A sheet.
    struct Reference {
        QRect cells;
        QColor color;
    };
    SheetGeometry *const m_sheet;
    QSizeF m_whole; // all of the sheet, of which the content is what is used and seen
    QRect m_cursor;
    bool m_cursorShown = false;
    QList<QRect> m_cells;
    QList<QRect> m_saidCells; // as LibreOffice gave them, twips
    QList<QRect> m_copied;
    QList<Reference> m_references;
    QRect m_fillArea; // twips
    bool m_onFill = false; // pressed on the handle, and not moved yet
    QColor m_accentColor = QColor(61, 174, 233);
    // Whether what LibreOffice says next is selected is cells, and not text in one.
    bool m_cellsNext = false;
    // How each sheet was left.
    struct Place {
        QPointF scroll;
        QPoint cursor{-1, -1};
    };
    QHash<QString, Place> m_places;
    QString m_placeName;
    // The cursor was shown before the sheet it is on was known.
    bool m_showDue = false;
    bool m_writingFormula = false;
};
