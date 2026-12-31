// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Editing.h"

Editing::Editing(QObject *owner)
    : QObject(owner)
{
    find();
}

// What an item is in; for what is in a popup, what the popup belongs to, not the window's overlay it is drawn in.
QObject *Editing::above(QObject *object)
{
    if (const auto *item = qobject_cast<QQuickItem *>(object)) {
        if (QObject *owner = item->parent(); owner && owner->inherits("QQuickPopup")) return owner;
        if (item->parentItem()) return item->parentItem();
        return object->parent();
    }
    if (object->inherits("QQuickPopup")) {
        if (auto *parent = object->property("parent").value<QQuickItem *>()) return parent;
    }
    return object->parent();
}

void Editing::find()
{
    // One that holds them itself looks no further.
    if (m_holder == this) return;
    for (const QMetaObject::Connection &connection : std::as_const(m_following)) disconnect(connection);
    m_following.clear();
    Editing *found = nullptr;
    // Anything on the way may still be put somewhere else: a menu made before its button is in the window.
    for (QObject *object = parent(); object; object = above(object)) {
        if (object != parent()) {
            auto *held = qobject_cast<Editing *>(qmlAttachedPropertiesObject<Editing>(object, false));
            if (held && held->m_holder == held) {
                found = held;
                break;
            }
        }
        if (auto *item = qobject_cast<QQuickItem *>(object)) m_following << connect(item, &QQuickItem::parentChanged, this, &Editing::find);
        else if (object->inherits("QQuickPopup")) m_following << connect(object, SIGNAL(parentChanged()), this, SLOT(find()));
    }
    if (found) m_following << connect(found, &Editing::changed, this, &Editing::changed);
    if (found == m_holder) return;
    m_holder = found;
    Q_EMIT changed();
}

void Editing::hold()
{
    if (m_holder == this) return;
    for (const QMetaObject::Connection &connection : std::as_const(m_following)) disconnect(connection);
    m_following.clear();
    m_holder = this;
}

void Editing::setDocument(OfficeDocument *document)
{
    hold();
    if (m_document == document) return;
    m_document = document;
    Q_EMIT changed();
}

void Editing::setView(QQuickItem *view)
{
    hold();
    if (m_view == view) return;
    m_view = view;
    Q_EMIT changed();
}

void Editing::setEditor(QQuickItem *editor)
{
    hold();
    if (m_editor == editor) return;
    m_editor = editor;
    Q_EMIT changed();
}
