// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// When the show goes on from a slide: on a click, or by itself after a while.
Row {
    id: root

    // Seconds, -1 for on a click, null for slides that differ. Filling a row, it leaves how many to another.
    property var after: -1
    property bool fill: false
    signal picked(real after)

    spacing: Kirigami.Units.smallSpacing
    Office.JoinedButtons {
        id: buttons
        fill: root.fill
        width: root.fill ? root.width : implicitWidth
        height: Office.SettingStyle.fieldHeight
        model: [{ text: i18nc("the next slide comes", "On Click"), tip: i18n("The next slide comes on a click") }, { text: i18nc("the next slide comes", "After"), tip: i18n("The next slide comes by itself after a while, or on a click before") }]
        currentIndex: root.after === null ? -1 : root.after < 0 ? 0 : 1
        onActivated: (index) => { if (index !== currentIndex) root.picked(index ? 5 : -1) }
    }
    Office.SecondsBox {
        visible: !root.fill && (root.after === null || root.after >= 0)
        width: Kirigami.Units.gridUnit * 3.5
        stored: root.after
        onSettled: (value) => root.picked(value)
    }
}
