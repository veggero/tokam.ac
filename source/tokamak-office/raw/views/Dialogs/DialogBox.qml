// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A box of a dialog, one thing after the other, or a grid.
GridLayout {
    id: root

    required property Office.DialogControl control
    readonly property bool grid: root.control.type === "grid"
    readonly property bool down: root.control.values.vertical === true
    // Whether it holds other boxes, which stand further apart than fields do.
    readonly property bool ofBoxes: root.control.children.some(c => ["container", "frame", "grid", "tabcontrol", "treelistbox"].includes(c.type)) && !root.control.named

    columns: !root.grid && root.down ? 1 : -1
    columnSpacing: root.ofBoxes ? Kirigami.Units.gridUnit : Office.SettingStyle.columnGap
    rowSpacing: root.ofBoxes ? Kirigami.Units.largeSpacing : Office.SettingStyle.rowGap

    Repeater {
        model: root.control.parts
        delegate: Office.DialogItem {
            required property Office.DialogControl part
            control: part
        }
    }
}
