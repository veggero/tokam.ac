// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "PopupGuard.h"

#include <QtQuick/private/qquickwindow_p.h>
#include <QtQuickTemplates2/private/qquickoverlay_p.h>
#include <QtQuickTemplates2/private/qquickpopup_p.h>

PopupGuard *PopupGuard::of(QQuickWindow *window) {
    if (!window) return nullptr;
    if (auto *guard = window->findChild<PopupGuard *>(QString(), Qt::FindDirectChildrenOnly)) return guard;
    return new PopupGuard(window);
}

PopupGuard::PopupGuard(QQuickWindow *window) : QObject(window), m_window(window), m_overlay(QQuickOverlay::overlay(window)) {
    if (!m_overlay) return;
    connect(m_overlay, &QQuickItem::childrenChanged, this, &PopupGuard::follow);
    follow();
}

// Each popup shown in the overlay, followed once; one already gone from the window let go now.
void PopupGuard::follow() {
    if (!m_overlay) return;
    for (QQuickItem *child : m_overlay->childItems()) {
        auto *popup = qobject_cast<QQuickPopup *>(child->parent());
        if (!popup || popup->popupItem() != child) continue;
        connect(popup, &QQuickPopup::windowChanged, this, &PopupGuard::popupMoved, Qt::UniqueConnection);
        if (popup->window() != m_window) release(popup);
    }
}

void PopupGuard::popupMoved(QQuickWindow *window) {
    if (window != m_window) release(qobject_cast<QQuickPopup *>(sender()));
}

// Not while the window itself goes: its items leave it one by one then, and a
// focus change in a window half torn down crashes.
void PopupGuard::release(QQuickPopup *popup) {
    if (QQuickWindowPrivate::get(m_window)->inDestructor) return;
    QQuickItem *item = popup ? popup->popupItem() : nullptr;
    if (!item || !m_overlay || item->parentItem() != m_overlay) return;
    item->setParentItem(nullptr);
    item->setVisible(false);
}
