// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DialogPainting.h"
#include "LokKeys.h"
#include "Protocol.h"

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>
#include <QPainter>
#include <QQuickWindow>

DialogPainting::DialogPainting(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAcceptedMouseButtons(Qt::LeftButton | Qt::MiddleButton | Qt::RightButton);
    setAcceptHoverEvents(true);
    setFlag(ItemIsFocusScope);
}

void DialogPainting::setDialog(DialogWindow *dialog)
{
    if (dialog == m_dialog) return;
    if (m_dialog) m_dialog->disconnect(this);
    m_dialog = dialog;
    if (dialog) connect(dialog, &DialogWindow::invalidated, this, [this] { m_due.start(0, this); });
    m_due.start(0, this);
    Q_EMIT dialogChanged();
}

void DialogPainting::setDocument(OfficeDocument *document)
{
    if (document == m_document) return;
    m_document = document;
    m_due.start(0, this);
    Q_EMIT documentChanged();
}

qreal DialogPainting::ratio() const { return QQuickItem::window() ? QQuickItem::window()->effectiveDevicePixelRatio() : 1; }

void DialogPainting::paint(QPainter *painter)
{
    if (!m_picture.isNull()) painter->drawImage(boundingRect(), m_picture);
}

void DialogPainting::geometryChange(const QRectF &geometry, const QRectF &old)
{
    QQuickPaintedItem::geometryChange(geometry, old);
    if (geometry.size() == old.size() || !m_document || !window() || geometry.width() < 1 || geometry.height() < 1) return;
    m_document->send({Protocol::ResizeWindow, window(), qRound(width()), qRound(height())});
    m_due.start(0, this);
}

void DialogPainting::timerEvent(QTimerEvent *event)
{
    if (event->timerId() != m_due.timerId()) return QQuickPaintedItem::timerEvent(event);
    m_due.stop();
    if (!m_document || !window() || width() < 1 || height() < 1) return;
    const QPointer<DialogPainting> self(this);
    m_document->ask({Protocol::PaintWindow, 0, window(), 0, 0, qRound(width() * ratio()), qRound(height() * ratio()), ratio()}, [self](const QCborValue &answer) {
        const QCborArray picture = answer.toArray();
        const int width = int(picture.at(0).toInteger()), height = int(picture.at(1).toInteger());
        const QByteArray bytes = picture.at(2).toByteArray();
        if (!self || width < 1 || bytes.size() < qsizetype(width) * height * 4) return;
        self->m_picture = QImage(reinterpret_cast<const uchar *>(bytes.constData()), width, height, QImage::Format_ARGB32_Premultiplied).copy();
        self->update();
    });
}

void DialogPainting::sendMouse(int type, const QPointF &position, int clicks, Qt::MouseButtons buttons, Qt::KeyboardModifiers modifiers)
{
    if (m_document) m_document->send({Protocol::Mouse, window(), type, qRound(position.x()), qRound(position.y()), clicks, LokKeys::buttons(buttons), LokKeys::modifiers(modifiers)});
}

void DialogPainting::mousePressEvent(QMouseEvent *event)
{
    forceActiveFocus(Qt::MouseFocusReason);
    sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, event->position(), 1, event->button(), event->modifiers());
}

void DialogPainting::mouseMoveEvent(QMouseEvent *event) { sendMouse(LOK_MOUSEEVENT_MOUSEMOVE, event->position(), 1, event->buttons(), event->modifiers()); }
void DialogPainting::hoverMoveEvent(QHoverEvent *event) { sendMouse(LOK_MOUSEEVENT_MOUSEMOVE, event->position(), 1, {}, event->modifiers()); }
void DialogPainting::mouseReleaseEvent(QMouseEvent *event) { sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONUP, event->position(), 1, event->button(), event->modifiers()); }
void DialogPainting::mouseDoubleClickEvent(QMouseEvent *event) { sendMouse(LOK_MOUSEEVENT_MOUSEBUTTONDOWN, event->position(), 2, event->button(), event->modifiers()); }

void DialogPainting::sendKey(QKeyEvent *event, int type)
{
    if (!m_document) return;
    const int code = LokKeys::key(event->key());
    const int character = event->text().isEmpty() ? 0 : event->text().at(0).unicode();
    m_document->send({Protocol::Key, window(), type, character, code | LokKeys::modifiers(event->modifiers())});
}

void DialogPainting::keyPressEvent(QKeyEvent *event) { sendKey(event, LOK_KEYEVENT_KEYINPUT); }
void DialogPainting::keyReleaseEvent(QKeyEvent *event) { sendKey(event, LOK_KEYEVENT_KEYUP); }
