// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The workbook's cell styles, each as it looks; the one of the selected cells is lit.
Office.PanelSection {
    id: section

    required property Item calc

    title: i18nc("@title:group", "Cell Style")
    name: "calc.styles"

    Office.StyleActions {
        id: actions
        family: "CellStyles"
        styles: section.calc.styles
        onChanged: section.calc.refresh()
    }
    buttons: [
        Office.MiniButton { icon.name: "list-add"; tip: i18n("New Style from Selection…"); onClicked: actions.askNew() },
        Office.MiniButton { id: more; icon.name: "overflow-menu"; tip: i18n("More about styles"); onClicked: menu.load().popup(more, 0, more.height) }
    ]
    Office.MenuLoader {
        id: menu
        sourceComponent: Menu {
            Office.CheckEntry { text: i18n("Show All Styles"); on: section.calc.allStyles; onTriggered: section.calc.allStyles = !on }
            Office.CommandEntry { command: "LoadStyles"; label: i18n("Load Styles from a File…") }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: Kirigami.Units.smallSpacing * 1.5
        rowSpacing: Kirigami.Units.smallSpacing * 1.5
        uniformCellWidths: true
        Repeater {
            model: section.calc.styles
            Office.StyleTile {
                id: tile
                required property var modelData
                look: modelData
                Layout.fillWidth: true
                current: section.calc.cells.style === modelData.name
                lit: pointer.hovered || activeFocus
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.text
                Accessible.checked: tile.current
                Keys.onReturnPressed: actions.change("apply", modelData.name)
                Keys.onSpacePressed: actions.change("apply", modelData.name)
                Keys.onMenuPressed: actions.openFor(modelData)
                HoverHandler { id: pointer }
                TapHandler { onTapped: actions.change("apply", tile.modelData.name) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: actions.openFor(tile.modelData) }
                ToolTip.text: modelData.text
                ToolTip.visible: pointer.hovered
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }
}
