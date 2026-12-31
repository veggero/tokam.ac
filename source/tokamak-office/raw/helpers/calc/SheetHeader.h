// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "view/DocumentView.h"

#include <QFont>

// The names of the columns over a sheet, or of the rows beside it, with the groups
// they are in: picked, dragged over and resized here. LibreOffice draws none.
class SheetHeader : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(DocumentView *view READ view WRITE setView NOTIFY viewChanged)
    // The rows', at the side.
    Q_PROPERTY(bool vertical MEMBER m_vertical WRITE setVertical NOTIFY viewChanged)
    Q_PROPERTY(QFont font MEMBER m_font WRITE setFont NOTIFY fontChanged)
    Q_PROPERTY(QColor color MEMBER m_color NOTIFY colorsChanged)
    Q_PROPERTY(QColor textColor MEMBER m_textColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor lineColor MEMBER m_lineColor NOTIFY colorsChanged)
    // Of the ones some of whose cells are selected, and of the ones selected whole.
    Q_PROPERTY(QColor touchedColor MEMBER m_touchedColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor pickedColor MEMBER m_pickedColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor pickedTextColor MEMBER m_pickedTextColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor accentColor MEMBER m_accentColor NOTIFY colorsChanged)
    // How many levels of groups there are, and the room they take before the names.
    Q_PROPERTY(int levels READ levels NOTIFY levelsChanged)
    Q_PROPERTY(qreal gutter READ gutter NOTIFY levelsChanged)
    Q_PROPERTY(qreal levelStep READ levelStep CONSTANT)
    // While an edge is dragged: where it is, and how large that makes it, in twips.
    Q_PROPERTY(bool resizing READ resizing NOTIFY resizingChanged)
    Q_PROPERTY(qreal resizeAt READ resizeAt NOTIFY resizingChanged)
    Q_PROPERTY(int resizeTo READ resizeTo NOTIFY resizingChanged)
    // The one under the pointer, -1 when none.
    Q_PROPERTY(int hovered READ hovered NOTIFY hoveredChanged)

public:
    explicit SheetHeader(QQuickItem *parent = nullptr);

    DocumentView *view() const { return m_view; }
    void setView(DocumentView *view);
    void setVertical(bool vertical);
    void setFont(const QFont &font);
    int levels() const { return m_levels; }
    qreal gutter() const;
    qreal levelStep() const;
    bool resizing() const { return m_resized; }
    qreal resizeAt() const { return m_resizeAt; }
    int resizeTo() const;
    int hovered() const { return m_hovered; }

    // The ones selected whole that this one is among, as [first, last, first, last…]; only itself when it is not.
    Q_INVOKABLE QVariantList pickedWith(int index) const;
    Q_INVOKABLE bool picked(int index) const;
    // Opens the groups of the first `level` levels, and folds the others.
    Q_INVOKABLE void showLevel(int level);
    // Folds the innermost open group this one is in, or opens the outermost folded one; false when there is none.
    Q_INVOKABLE bool foldAt(int index, bool folded);

Q_SIGNALS:
    void viewChanged();
    void fontChanged();
    void colorsChanged();
    void levelsChanged();
    void resizingChanged();
    void hoveredChanged();
    // To fold or open groups, as calc.fold takes it.
    void foldAsked(const QVariantMap &change);
    // An edge was dragged, to that many twips, or clicked twice.
    void resized(int index, int twips);
    void fitAsked(int index);
    void menuAsked(int index, const QPointF &at);
    // One was clicked while a formula is written.
    void named(int first, int last);

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseDoubleClickEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;
    void wheelEvent(QWheelEvent *event) override;
    void timerEvent(QTimerEvent *event) override;

private:
    struct Shown {
        int index;
        qreal from, size;
        bool afterHidden;
    };
    struct Fold {
        QRectF box; // the button
        QRectF line;
        int level;
        SheetAxis::Group group;
    };

    void place();
    bool mirrored() const;
    const SheetAxis &axis() const { return m_view->sheetGeometry()->axis(m_vertical); }
    qreal length() const { return m_vertical ? height() : width(); }
    // Along the header, from the first column on whichever side that is.
    qreal along(const QPointF &point) const;
    QRectF across(qreal from, qreal size, qreal start, qreal end) const;
    QList<Shown> shown() const;
    QList<Fold> folds() const;
    void askFold(int level, int number, bool folded, const QVariantList &before);
    // The one whose far edge is there, -1 when none.
    int edgeAt(qreal at) const;
    void pick(int index, int modifiers);
    void hover(const QPointF &point);

    QPointer<DocumentView> m_view;
    bool m_vertical = false;
    QFont m_font;
    QColor m_color, m_textColor, m_lineColor, m_touchedColor, m_pickedColor, m_pickedTextColor, m_accentColor;
    int m_levels = 0;
    int m_digits = 0;
    int m_hovered = -1;
    int m_resizing = -1;
    // Not only pressed: the edge moved.
    bool m_resized = false;
    qreal m_resizeFrom = 0;
    qreal m_resizeAt = 0;
    int m_picking = -1;
    int m_pickedLast = -1;
    qreal m_pointer = 0;
    QBasicTimer m_autoScroll;
};
