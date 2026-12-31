// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "WindowShortcuts.h"
#include "PopupGuard.h"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QQuickItem>
#include <QQuickRenderControl>
#include <QQuickWindow>
#include <QThread>
#include <QtQuick/private/qquickshortcut_p.h>
#include <QtQuickTemplates2/private/qquickpopup_p.h>

using ContextMatcher = bool (*)(QObject *, Qt::ShortcutContext);
// Qt Quick's hook for what a Shortcut's context means (qquickshortcut.cpp).
ContextMatcher qt_quick_shortcut_context_matcher();
void qt_quick_set_shortcut_context_matcher(ContextMatcher matcher);

namespace {

// A menu's or tooltip's window stands for the window that opened it.
QWindow *opener(QWindow *window) {
    while (window && (window->type() == Qt::Popup || window->type() == Qt::ToolTip) && window->transientParent())
        window = window->transientParent();
    return window;
}

ContextMatcher s_qtMatcher = nullptr;

QWindow *windowOf(QObject *object) {
    for (; object; object = object->parent()) {
        if (object->isWindowType()) return static_cast<QWindow *>(object);
        if (auto *item = qobject_cast<QQuickItem *>(object)) return item->window();
        if (auto *popup = qobject_cast<QQuickPopup *>(object); popup && popup->window()) return popup->window();
    }
    return nullptr;
}

bool ownWindowMatcher(QObject *shortcut, Qt::ShortcutContext context) {
    if (!s_qtMatcher || !s_qtMatcher(shortcut, context)) return false;
    if (context != Qt::WindowShortcut) return true;
    QWindow *window = windowOf(shortcut);
    if (QWindow *rendered = QQuickRenderControl::renderWindowFor(qobject_cast<QQuickWindow *>(window))) window = rendered;
    return window && opener(window) == WindowShortcuts::keyWindow();
}

// Wraps whatever matcher is in place. QtQuick.Templates puts its own in when
// it is first imported, which is after Studio is loaded, so this looks again
// each time a window is shown, before any key reaches it. A Shortcut keeps
// the matcher it was registered with, so the ones made before are registered
// again.
void wrapMatcher() {
    const ContextMatcher current = qt_quick_shortcut_context_matcher();
    if (current == &ownWindowMatcher) return;
    s_qtMatcher = current;
    qt_quick_set_shortcut_context_matcher(&ownWindowMatcher);
    for (QWindow *window : QGuiApplication::allWindows())
        for (QQuickShortcut *shortcut : window->findChildren<QQuickShortcut *>()) {
            if (shortcut->context() != Qt::WindowShortcut) continue;
            shortcut->setContext(Qt::ApplicationShortcut);
            shortcut->setContext(Qt::WindowShortcut);
        }
}

// Each window, as it is shown, gets its shortcuts scoped and its popups guarded (PopupGuard).
class ShowWatcher : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *object, QEvent *event) override {
        if (event->type() != QEvent::Show || !object->isWindowType()) return false;
        wrapMatcher();
        if (auto *window = qobject_cast<QQuickWindow *>(object)) PopupGuard::of(window);
        return false;
    }
};

// From the moment the Studio module is loaded, in the app and under qml alike;
// set up on the application's thread, as QML may load the module on another.
// The windows shown by then have their popups guarded at once.
void watchWindows() {
    auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance());
    if (!app) return;
    const auto watch = [app] {
        app->installEventFilter(new ShowWatcher(app));
        for (QWindow *window : QGuiApplication::topLevelWindows())
            if (auto *quick = qobject_cast<QQuickWindow *>(window); quick && quick->isVisible()) PopupGuard::of(quick);
    };
    if (QThread::currentThread() == app->thread()) watch();
    else QMetaObject::invokeMethod(app, watch, Qt::QueuedConnection);
}
Q_COREAPP_STARTUP_FUNCTION(watchWindows)

} // namespace

QWindow *WindowShortcuts::keyWindow() {
    return opener(QGuiApplication::focusWindow());
}
