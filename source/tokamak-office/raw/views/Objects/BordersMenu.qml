// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The button of the borders of the selected cells, of a sheet or of a table: draws the ones drawn last, the arrow opens the others.
Office.CommandMenuButton {
    id: root

    // The dialog that has all there is about them.
    property string more: "FormatCellBorders"

    command: "SetBorderStyle"
    split: true
    label: i18n("Borders")
    tip: i18nc("@info:tooltip borders to draw", "Borders: %1", Office.BorderPen.last.text)
    iconName: "format-border-set-" + Office.BorderPen.last.icon
    run: () => Office.Editing.document.call("borders.setBorders", { lines: Office.BorderPen.last.lines, line: Office.BorderPen.line, title: i18nc("a step of Undo", "Borders") })

    popup: Office.Popover {
        id: popover
        padding: Kirigami.Units.largeSpacing
        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            Office.BorderChoices { active: popover.visible; Layout.fillWidth: true }
            Kirigami.Separator { Layout.fillWidth: true }
            ItemDelegate {
                Layout.fillWidth: true
                text: i18nc("@action:button", "More Borders…")
                icon.name: "configure"
                onClicked: { popover.close(); Office.Editing.editor.run(root.more) }
            }
        }
    }
}
