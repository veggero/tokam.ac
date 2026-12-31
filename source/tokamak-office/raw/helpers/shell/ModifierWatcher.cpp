// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ModifierWatcher.h"

#include "KeyText.h"
#include "WindowShortcuts.h"

#include <QGuiApplication>

ModifierWatcher::ModifierWatcher(QObject *parent)
    : QObject(parent)
{
    if (auto *gui = qobject_cast<QGuiApplication *>(QCoreApplication::instance())) {
        gui->installEventFilter(this);
        // Whatever is already held when this is first reached from QML. The
        // singleton is created lazily, which can easily be mid-interaction.
        m_modifiers = QGuiApplication::queryKeyboardModifiers();
        readFocus(gui->focusObject());
        connect(gui, &QGuiApplication::focusObjectChanged, this, &ModifierWatcher::readFocus);
        connect(gui, &QGuiApplication::focusWindowChanged, this, &ModifierWatcher::keyWindowChanged);
    }
}

QWindow *ModifierWatcher::keyWindow() const { return WindowShortcuts::keyWindow(); }

void ModifierWatcher::readFocus(QObject *focus)
{
    const bool editing = focus && (focus->inherits("QQuickTextInput") || focus->inherits("QQuickTextEdit"));
    if (editing == m_editingText) return;
    m_editingText = editing;
    Q_EMIT editingTextChanged();
}

void ModifierWatcher::set(Qt::KeyboardModifiers m)
{
    if (m == m_modifiers) return;
    m_modifiers = m;
    Q_EMIT modifiersChanged();
}

void ModifierWatcher::setNavigating(bool navigating)
{
    if (navigating == m_keyboardNavigating) return;
    m_keyboardNavigating = navigating;
    Q_EMIT keyboardNavigatingChanged();
}

bool ModifierWatcher::holding(const QVariantList &keys) const
{
    for (const QKeySequence &s : KeyText::sequences(keys))
        if (s.count() == 1 && m_held.contains(s[0].key())) return true;
    return false;
}

bool ModifierWatcher::eventFilter(QObject *watched, QEvent *event)
{
    switch (event->type()) {
    case QEvent::ShortcutOverride:
    case QEvent::KeyPress: {
        // A key a shortcut takes never arrives as a press.
        const auto *key = static_cast<QKeyEvent *>(event);
        if (!key->isAutoRepeat()) m_held.insert(key->key());
        if (event->type() == QEvent::ShortcutOverride) break;
        static const QSet<int> moves = { Qt::Key_Tab, Qt::Key_Backtab, Qt::Key_Left, Qt::Key_Right, Qt::Key_Up,
                                         Qt::Key_Down, Qt::Key_Home, Qt::Key_End, Qt::Key_PageUp, Qt::Key_PageDown };
        if (moves.contains(key->key())) setNavigating(true);
        set(key->modifiers());
        break;
    }
    case QEvent::MouseButtonPress:
    case QEvent::TouchBegin:
    case QEvent::TabletPress:
        setNavigating(false);
        set(static_cast<QInputEvent *>(event)->modifiers());
        break;
    case QEvent::KeyRelease:
        if (const auto *key = static_cast<QKeyEvent *>(event); !key->isAutoRepeat()) m_held.remove(key->key());
        [[fallthrough]];
    case QEvent::MouseButtonRelease:
    case QEvent::MouseMove:
        // QInputEvent::modifiers() is the state *including* this event, so a
        // Ctrl press reports Ctrl held and its release reports it gone -
        // no need to track the keys individually.
        set(static_cast<QInputEvent *>(event)->modifiers());
        break;
    case QEvent::WindowDeactivate:
        // Whatever is let go of elsewhere never comes back as a release.
        m_held.clear();
        break;
    case QEvent::WindowActivate:
    case QEvent::FocusIn:
        // Modifiers changed while the app was in the background, or a key
        // release went to another window: resync rather than stay stuck on a
        // Ctrl the user has long since let go of.
        set(QGuiApplication::queryKeyboardModifiers());
        break;
    default:
        break;
    }
    return QObject::eventFilter(watched, event);
}
