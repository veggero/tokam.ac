// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FieldFocus.h"

#include <QEventPoint>
#include <QGuiApplication>
#include <QPointerEvent>
#include <QQuickItem>

namespace {
// The deepest visible item under `pos`, in scene coordinates.
QQuickItem *itemAt(QQuickItem *item, QPointF pos) {
    QQuickItem *found = nullptr;
    for (QQuickItem *at = item; at;) {
        found = at;
        at = at->childAt(at->mapFromScene(pos).x(), at->mapFromScene(pos).y());
    }
    return found;
}

// The field's own control: a text field (with a search field's buttons), or
// the spin box or combo box whose content item it is.
QQuickItem *controlOf(QQuickItem *field) {
    QQuickItem *up = field->parentItem();
    if (up && up->inherits("QQuickControl") && up->property("contentItem").value<QQuickItem *>() == field) return up;
    return field;
}

bool inside(QQuickItem *item, const char *className) {
    for (QQuickItem *at = item; at; at = at->parentItem())
        if (at->inherits(className)) return true;
    return false;
}
}

void FieldFocus::setWindow(QQuickWindow *window) {
    if (m_window == window) return;
    if (m_window) m_window->removeEventFilter(this);
    m_window = window;
    if (m_window) m_window->installEventFilter(this);
    emit windowChanged();
}

void FieldFocus::commitTyping() {
    for (QWindow *window : QGuiApplication::topLevelWindows()) {
        auto *quick = qobject_cast<QQuickWindow *>(window);
        const QPointer<QQuickItem> field = quick ? quick->activeFocusItem() : nullptr;
        if (!field || !(field->inherits("QQuickTextInput") || field->inherits("QQuickTextEdit"))) continue;
        controlOf(field)->setFocus(false, Qt::OtherFocusReason);
        // Unless what it wrote hid it, as a new subtitle's words go once added.
        if (field && field->isVisible() && field->isEnabled()) field->forceActiveFocus(Qt::OtherFocusReason);
    }
}

bool FieldFocus::eventFilter(QObject *watched, QEvent *event) {
    if (watched == m_window && (event->type() == QEvent::MouseButtonPress || event->type() == QEvent::TouchBegin
                                || event->type() == QEvent::TabletPress)) {
        auto *pointer = static_cast<QPointerEvent *>(event);
        if (pointer->pointCount() > 0) pressed(pointer->point(0).scenePosition());
    }
    return QObject::eventFilter(watched, event);
}

void FieldFocus::pressed(QPointF scenePos) {
    QQuickItem *field = m_window->activeFocusItem();
    if (!field || !field->inherits("QQuickTextInput")) return;
    QQuickItem *control = controlOf(field);
    if (control->contains(control->mapFromScene(scenePos))) return;
    if (inside(itemAt(m_window->contentItem(), scenePos), "QQuickPopupItem")) return;
    // Once the press is delivered: what it landed on may take the keys itself.
    // The focus then goes back to the window itself, whose shortcuts answer:
    // the field and every focus scope holding it let go, or a scope would
    // hand it straight back to the field.
    QMetaObject::invokeMethod(this, [this, field = QPointer<QQuickItem>(field)] {
        if (!m_window || !field || m_window->activeFocusItem() != field) return;
        for (QQuickItem *at = field; at && at != m_window->contentItem(); at = at->parentItem())
            if (at == field || at->isFocusScope()) at->setFocus(false, Qt::MouseFocusReason);
    }, Qt::QueuedConnection);
}
