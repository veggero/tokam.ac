// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "KeyRelay.h"

#include <QCoreApplication>
#include <QKeyEvent>

void KeyRelay::setFrom(QQuickItem *from)
{
    if (m_from == from) return;
    if (m_from) m_from->removeEventFilter(this);
    m_from = from;
    if (from) from->installEventFilter(this);
    Q_EMIT changed();
}

bool KeyRelay::eventFilter(QObject *watched, QEvent *event)
{
    switch (event->type()) {
    case QEvent::KeyPress:
    case QEvent::ShortcutOverride: {
        auto *key = static_cast<QKeyEvent *>(event);
        if (m_keys.contains(key->key()) && !(key->modifiers() & (Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier))) {
            event->accept();
            if (event->type() == QEvent::KeyPress) Q_EMIT caught(key->key(), int(key->modifiers()));
            return true;
        }
        [[fallthrough]];
    }
    case QEvent::KeyRelease:
    case QEvent::InputMethod:
        if (!m_to) return false;
        QCoreApplication::sendEvent(m_to, event);
        return true;
    default: return QObject::eventFilter(watched, event);
    }
}
