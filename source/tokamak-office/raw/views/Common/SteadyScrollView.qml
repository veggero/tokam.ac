// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// A page that scrolls down, with pictures in it that keep their shape: they are lower beside a scroll bar, and might
// then do without it, so by itself it would come and go without end and the window hang. This one goes only once
// everything fits as wide as it is without it.
ScrollView {
    id: root

    property bool barred: false
    readonly property real missing: root.contentHeight - root.availableHeight
    readonly property real missingWide: root.contentHeight * root.width / Math.max(1, root.availableWidth) - root.availableHeight
    // Later: the bar takes room from what tells whether there is one.
    onMissingChanged: Qt.callLater(root.judge)
    onMissingWideChanged: Qt.callLater(root.judge)
    function judge() {
        if (root.missing > 0) root.barred = true
        else if (root.missingWide <= 0) root.barred = false
    }

    ScrollBar.vertical.policy: root.barred ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
}
