// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// One line of settings a widget lays out itself: a SettingLabel first, then
// the cells it names. In a panel that puts names above their values, the name
// goes on a line of its own and every cell after it on the line under it, as
// NodeSettings' own rows do.
GridLayout {
    id: cells
    // Off for a line whose first cell is not a name.
    property bool named: true
    readonly property bool namesAbove: cells.named && !!Office.SettingStyle.panelOf(cells)?.settingLabelsAbove
    property real spacing: Office.SettingStyle.columnGap
    columnSpacing: cells.spacing
    rowSpacing: Office.SettingStyle.nameGap
    // A Repeater is a child the layout leaves out, its rows are the cells.
    columns: cells.namesAbove ? Math.max(1, cells.visibleChildren.filter(c => !(c instanceof Repeater)).length - 1) : -1
}
