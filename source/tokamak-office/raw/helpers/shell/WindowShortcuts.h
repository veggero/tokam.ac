// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

class QWindow;

// A window's shortcuts are live while the keys go to that window. Qt counts a
// window active, and its shortcuts with it, while any window it is the
// transient parent of has the focus: the Settings window, a file or folder
// dialog. Ctrl+Z typed in Settings undid the document behind it, Ctrl+S in a
// folder dialog saved it. From the moment the Studio module is loaded every
// Shortcut answers only in its own window, or in a menu or tooltip that
// window opened, which is part of it. An Action's keys are bound by Qt Quick
// Controls past this; one that must not fire from another window reads
// ModifierWatcher.keyWindow.
namespace WindowShortcuts {

// The window typed keys are meant for: the one with the focus or, while a
// menu or tooltip has it, the window that opened it. Null while the
// application is in the background.
QWindow *keyWindow();

}
