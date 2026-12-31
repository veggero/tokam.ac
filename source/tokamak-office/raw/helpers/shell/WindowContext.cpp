// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "WindowContext.h"

#include <QQuickWindow>

WindowContext::WindowContext(QObject *owner)
    : QObject(owner)
    , m_item(qobject_cast<QQuickItem *>(owner))
{
    if (!m_item) return;
    connect(m_item, &QQuickItem::windowChanged, this, &WindowContext::follow);
    follow();
}

WindowContext *WindowContext::held() const
{
    if (!m_item) return const_cast<WindowContext *>(this);
    QQuickWindow *window = m_item->window();
    return window ? qobject_cast<WindowContext *>(qmlAttachedPropertiesObject<WindowContext>(window)) : nullptr;
}

void WindowContext::follow()
{
    disconnect(m_following);
    if (WindowContext *window = held()) m_following = connect(window, &WindowContext::changed, this, &WindowContext::changed);
    Q_EMIT changed();
}

void WindowContext::showSettings(const QString &category)
{
    if (WindowContext *window = held()) Q_EMIT window->settingsRequested(category);
}
