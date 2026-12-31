// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// A scroll bar that stands in a gutter beside what it scrolls rather than on
// top of it: Breeze draws one as wide as a widget's, which would cover
// whatever ends at the view's edge. `room` is what it takes while it shows -
// its width, or its height laid across - for the view to leave free.
ScrollBar {
    id: bar

    // A step behind, as the bar sizes itself by the view.
    property real room: 0
    Binding on room { value: bar.visible ? (bar.vertical ? bar.width : bar.height) : 0; delayed: true }
}
