// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>

class QQuickPopup;

// A popup open, or fading out, in a window whose owner leaves the window - a
// tooltip on a render's Pause button as a click on the timeline swaps the
// sidebar, a combo box's list as its row is rebuilt, a menu as File › New
// drops the document - is left by Qt (6.9 and 6.10 at least) in the window's
// overlay with no window of its own, and the next press or release there asks
// that popup for its window's overlay, gets none and crashes
// (QQuickPopup::overlayEvent). Every window the application shows gets a
// guard, which follows each popup that comes into its overlay and, when one
// leaves the window, takes its picture out of the overlay at once, as Qt does
// once a popup has finished closing; it comes back by itself if the popup is
// shown again. Each window gets its guard as it is shown (WindowShortcuts.cpp).
class PopupGuard : public QObject {
    Q_OBJECT

public:
    // The guard of `window`, made with it the first time.
    static PopupGuard *of(QQuickWindow *window);

private:
    explicit PopupGuard(QQuickWindow *window);
    void follow();
    void popupMoved(QQuickWindow *window);
    void release(QQuickPopup *popup);

    QQuickWindow *m_window;
    QPointer<QQuickItem> m_overlay;
};
