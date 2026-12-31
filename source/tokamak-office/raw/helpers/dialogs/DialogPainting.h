// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "DialogWindow.h"
#include "OfficeDocument.h"

#include <QBasicTimer>
#include <QImage>
#include <QQuickPaintedItem>

// The picture of a window LibreOffice draws itself, asked for again where it changes. What is done to it
// with the pointer and the keys goes to that window.
class DialogPainting : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(DialogWindow *dialog READ dialog WRITE setDialog NOTIFY dialogChanged)
    Q_PROPERTY(OfficeDocument *document MEMBER m_document WRITE setDocument NOTIFY documentChanged)

public:
    explicit DialogPainting(QQuickItem *parent = nullptr);

    DialogWindow *dialog() const { return m_dialog; }
    void setDialog(DialogWindow *dialog);
    void setDocument(OfficeDocument *document);
    void paint(QPainter *painter) override;

Q_SIGNALS:
    void dialogChanged();
    void documentChanged();

protected:
    void geometryChange(const QRectF &geometry, const QRectF &old) override;
    void timerEvent(QTimerEvent *event) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseDoubleClickEvent(QMouseEvent *event) override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void keyPressEvent(QKeyEvent *event) override;
    void keyReleaseEvent(QKeyEvent *event) override;

private:
    int window() const { return m_dialog ? m_dialog->id().toInt() : 0; }
    qreal ratio() const;
    void sendMouse(int type, const QPointF &position, int clicks, Qt::MouseButtons buttons, Qt::KeyboardModifiers modifiers);
    void sendKey(QKeyEvent *event, int type);

    QPointer<DialogWindow> m_dialog;
    QPointer<OfficeDocument> m_document;
    QImage m_picture;
    // Asked for once however many places changed meanwhile.
    QBasicTimer m_due;
};
