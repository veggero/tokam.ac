// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// What a list of a dialog lies in. What scrolls has to be its first child.
ScrollView {
    id: root

    property real headerHeight: 0
    Kirigami.StyleHints.showFramedBackground: true
    // The bars are inside of the frame, and of a list of any length still easy to take hold of.
    topPadding: 1 + root.headerHeight
    leftPadding: 1
    rightPadding: ScrollBar.vertical.visible ? ScrollBar.vertical.implicitWidth : 1
    bottomPadding: ScrollBar.horizontal.visible ? ScrollBar.horizontal.implicitHeight : 1
    ScrollBar.vertical.minimumSize: Math.min(1, Kirigami.Units.gridUnit * 1.5 / Math.max(1, root.availableHeight))
}
