// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What the chart selected is drawn as, and what is written on it.
Office.PanelSection {
    id: section

    title: i18nc("@title:group", "Chart")
    name: "object.chart"
    readonly property Office.ObjectLook look: Office.ObjectLook { script: "charts"; active: section.visible }
    readonly property var now: section.look.now
    readonly property bool round: ["pie", "donut"].includes(section.now.Type)

    GridLayout {
        columns: 4
        rowSpacing: Kirigami.Units.smallSpacing
        columnSpacing: Kirigami.Units.smallSpacing
        uniformCellWidths: true
        Layout.fillWidth: true
        Repeater {
            model: Office.ChartTypes.all
            ToolButton {
                id: tile
                required property var modelData
                readonly property bool current: tile.modelData.id === section.now.Type
                Layout.fillWidth: true
                flat: tile.current
                checkable: tile.current
                checked: tile.current
                display: AbstractButton.IconOnly
                icon.name: tile.modelData.icon
                text: tile.modelData.text
                onClicked: { checked = Qt.binding(() => tile.current); section.look.set({ Type: tile.modelData.id }, i18nc("@action:undo", "Type of Chart")) }
                ToolTip.text: tile.modelData.text
                ToolTip.visible: hovered
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }
    Button {
        visible: section.now.Own ?? false
        text: i18nc("@action:button the numbers of a chart", "Edit Data…")
        icon.name: "table"
        Layout.fillWidth: true
        onClicked: Office.Editing.editor.editChart()
    }
    Office.SettingRow {
        visible: section.now.Spread !== undefined && !section.round && section.now.Type !== "points" && section.now.Colors.length > 1
        label: i18nc("@label:listbox how the rows of numbers of a chart are put", "Series")
        Office.ObjectChoice {
            look: section.look
            name: "Spread"
            title: i18nc("@action:undo", "Series of the Chart")
            choices: [["side", i18nc("@item rows of numbers of a chart", "Side by side")], ["stacked", i18nc("@item rows of numbers of a chart", "Stacked")], ["share", i18nc("@item rows of numbers of a chart", "Shares of the whole")]]
        }
    }
    Office.SettingRow {
        label: i18nc("@label:textbox of a chart", "Title")
        TextField {
            id: heading
            readonly property string stored: section.now.Title ?? ""
            Layout.fillWidth: true
            text: heading.stored
            placeholderText: i18nc("@info:placeholder no title", "None")
            Accessible.name: i18nc("@label:textbox of a chart", "Title")
            onStoredChanged: if (!activeFocus) text = stored
            onEditingFinished: if (text !== heading.stored) section.look.set({ Title: text }, i18nc("@action:undo", "Title of the Chart"))
            Keys.onEscapePressed: { text = heading.stored; Office.Editing.view.forceActiveFocus() }
        }
    }
    Office.SettingRow {
        label: i18nc("@label:listbox what the colors of a chart are", "Legend")
        Office.ObjectChoice {
            look: section.look
            name: "Legend"
            title: i18nc("@action:undo", "Legend of the Chart")
            choices: [["NONE", i18nc("@item no legend", "None")], ["RIGHT", i18nc("@item where the legend is", "At the right")], ["LEFT", i18nc("@item where the legend is", "At the left")], ["TOP", i18nc("@item where the legend is", "Above")], ["BOTTOM", i18nc("@item where the legend is", "Below")]]
        }
    }
    Office.SettingRow {
        label: i18nc("@label:listbox what is written by the bars of a chart", "Labels")
        Office.ObjectChoice {
            look: section.look
            name: "Labels"
            title: i18nc("@action:undo", "Labels of the Chart")
            choices: [[0, i18nc("@item no labels", "None")], [1, i18nc("@item the labels of a chart", "Numbers")], ...(section.round ? [[2, i18nc("@item the labels of a chart", "Percentages")], [3, i18nc("@item the labels of a chart", "Both")]] : [])]
        }
    }
    Office.SettingRow {
        visible: section.now.TextSize !== undefined
        label: i18nc("@label:spinbox of a chart", "Text size")
        Office.ObjectNumber { look: section.look; name: "TextSize"; unit: "pt"; least: 4; most: 96; title: i18nc("@action:undo", "Text Size of the Chart") }
    }
    Office.ObjectSwitch { visible: section.now.Grid !== undefined; look: section.look; name: "Grid"; text: i18nc("@option:check of a chart", "Lines across") }
    Repeater {
        // Not the colors themselves, that a change of one would make all again.
        model: section.now.Colors?.length ?? 0
        Office.SettingRow {
            id: one
            required property int index
            readonly property var series: section.now.Colors[one.index] ?? ({ name: "", color: 0 })
            label: one.series.name
            Office.ColorBox {
                Layout.fillWidth: true
                name: one.series.name
                color: one.series.color
                onPicked: (color) => section.look.ask("set", { values: { Colors: { at: one.index, color: color } }, title: i18nc("@action:undo", "Color of the Chart") })
            }
        }
    }
}
