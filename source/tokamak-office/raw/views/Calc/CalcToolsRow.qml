// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The rest: what is done to a sheet now and then.
Office.CommandRow {
    id: row

    required property Item calc

    Office.CommandButton { command: "GoalSeekDialog"; labelled: true; label: i18nc("@action:button", "Goal Seek…") }
    Office.CommandButton { command: "SolverDialog"; icon.name: "crosshairs"; labelled: true; label: i18nc("@action:button", "Solver…") }
    Office.ScenarioButton {}
    Office.CommandMenuButton {
        command: "DescriptiveStatisticsDialog"
        iconName: "view-statistics"
        labelled: true
        label: i18n("Statistics")
        popup: Office.CommandMenu {
            commands: ["DescriptiveStatisticsDialog", "SamplingDialog", "", "CorrelationDialog", "CovarianceDialog", "RegressionDialog", "AnalysisOfVarianceDialog", "", "MovingAverageDialog", "ExponentialSmoothingDialog", "FourierAnalysisDialog", "", "TTestDialog", "FTestDialog", "ZTestDialog", "ChiSquareTestDialog"]
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "AutoComplete"; icon.name: "autocorrection"; labelled: true; label: i18nc("@option:check finish words as they were written in the column", "Complete While Typing"); on: row.calc.modes.completing ?? false }
    Office.CommandSeparator {}
    Office.CommandButton { command: "Calculate"; labelled: true }
    Office.CommandButton { command: "EditLinks"; icon.name: "link"; labelled: true; label: i18n("Links to Other Files…"); enabled: row.calc.modes.links ?? false }
    Office.CommandSeparator {}
    Office.CommandButton { command: "RunMacro"; labelled: true; label: i18n("Run Macro") }
}
