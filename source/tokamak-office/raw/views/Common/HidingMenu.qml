// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// A menu whose arrow keys pass over the entries it hides because they do not
// apply to what was clicked. Those must take no focus while hidden, as
// MenuEntry and SubMenuEntry's entries do: Up and Down, left to the menu
// itself, pass over entries that take no focus, where the style's list would
// move its highlight onto a hidden one, for Return to run unseen.
Menu {
    Component.onCompleted: contentItem.keyNavigationEnabled = false
}
