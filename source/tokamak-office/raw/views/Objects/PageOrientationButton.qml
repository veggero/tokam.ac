// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Which way a page is turned.
Office.CommandMenuButton {
    id: root

    // Of the scripts: width, height and margins in 1/100 mm, `landscape`.
    property var page: ({})
    // LibreOffice's properties of a page style to set, and what the step is called.
    signal asked(var values, string title)

    command: "Orientation"
    label: i18nc("@action:button of a page", "Orientation")
    labelled: true
    popup: Menu {
        id: orientation
        function turn(landscape) {
            if (landscape !== root.page.landscape) root.asked({ IsLandscape: landscape, Width: root.page.height, Height: root.page.width }, i18n("Orientation"))
        }
        Office.CheckEntry { text: i18nc("@option:radio of a page", "Portrait"); on: root.page.landscape === false; onTriggered: orientation.turn(false) }
        Office.CheckEntry { text: i18nc("@option:radio of a page", "Landscape"); on: root.page.landscape === true; onTriggered: orientation.turn(true) }
    }
}
