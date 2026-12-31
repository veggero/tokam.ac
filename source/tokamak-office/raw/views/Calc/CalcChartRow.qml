// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The chart selected, or the part of it that is while it is edited: what it is drawn from, and how.
Office.CommandRow {
    id: row

    required property Item calc

    // LibreOffice changes a chart only while it is edited.
    component Change: Office.CommandButton {
        id: change
        labelled: true
        enabled: true
        run: () => row.calc.changeChart(change.command)
    }

    Change { command: "DiagramType"; icon.name: "office-chart-bar"; label: i18nc("@action:button of a chart", "Type…") }
    Change { command: "DataRanges"; icon.name: "table"; label: i18nc("@action:button of a chart", "Data…") }
    Office.CommandSeparator {}
    Change { command: "InsertMenuTitles"; icon.name: "insert-text"; label: i18nc("@action:button of a chart", "Titles…") }
    Change { command: "ToggleLegend"; icon.name: "view-list-details"; label: i18nc("@option:check of a chart", "Legend"); on: row.calc.chart?.legend ?? false }
    Change { command: "InsertMenuAxes"; icon.name: "labplot-axis-horizontal"; label: i18nc("@action:button of a chart", "Axes…") }
    Change { command: "InsertMenuGrids"; icon.name: "show-grid"; label: i18nc("@action:button of a chart", "Grid Lines…") }
    Office.CommandMenuButton {
        command: "InsertMenuDataLabels"
        iconName: "insert-more-mark"
        labelled: true
        label: i18nc("@action:button of a chart", "Add")
        popup: Office.CommandMenu {
            commands: [["InsertMenuDataLabels", i18nc("@action:inmenu of a chart", "Data Labels…")], ["InsertMenuTrendlines", i18nc("@action:inmenu of a chart", "Trend Line…")], ["InsertMenuMeanValues", i18nc("@action:inmenu of a chart", "Mean Value Lines…")], ["InsertMenuYErrorBars", i18nc("@action:inmenu of a chart", "Error Bars…")]]
                .map(([command, label]) => ({ command, label, run: () => row.calc.changeChart(command) }))
        }
    }
    Office.CommandSeparator {}
    Change { command: "FormatSelection"; icon.name: "configure"; label: i18nc("@action:button of the part of a chart that is selected", "Format Selection…") }
    Change { command: "View3D"; icon.name: "draw-cuboid"; label: i18nc("@action:button of a chart", "3D View…"); enabled: row.calc.chart?.deep ?? false }
    Office.CommandSeparator {}
    Office.ArrangeButton {}
    Office.AlignButton {}
    Office.CommandButton { command: "ObjectTitleDescription"; labelled: true; icon.name: "preferences-desktop-accessibility-symbolic"; label: i18nc("@action:button what the picture says for people who do not see it", "Alt Text…") }
    Office.CommandButton { command: "TransformDialog"; labelled: true; label: i18nc("@action:button", "Position and Size…") }
}
