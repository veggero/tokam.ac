// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The usual conditional formatting, to give to the selected cells at once.
Office.Popover {
    id: gallery

    required property Item calc
    padding: Kirigami.Units.largeSpacing
    margins: Kirigami.Units.smallSpacing

    function ask(rule) {
        gallery.close()
        gallery.calc.askRule(rule)
    }
    function give(rule) {
        gallery.close()
        gallery.calc.giveRule(rule)
    }

    component Heading: Kirigami.ListSectionHeader { Layout.fillWidth: true }
    component Rule: Button {
        id: button
        required property var modelData
        flat: true
        padding: 2
        implicitWidth: sample.implicitWidth + 6
        implicitHeight: sample.implicitHeight + 6
        contentItem: Office.RuleSample { id: sample; rule: button.modelData }
        Accessible.name: Office.RuleWords.describe(button.modelData)
        onClicked: gallery.give(button.modelData)
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Heading { text: i18nc("@title:group conditional formatting", "Highlight cells") }
        GridLayout {
            columns: 2
            columnSpacing: 0
            rowSpacing: 0
            Repeater {
                model: [
                    { text: i18nc("@action:button highlight cells", "Above…"), icon: "view-sort-descending", rule: { operator: 2 } },
                    { text: i18nc("@action:button highlight cells", "Below…"), icon: "view-sort-ascending", rule: { operator: 1 } },
                    { text: i18nc("@action:button highlight cells", "Equal To…"), icon: "document-equal", rule: { operator: 0 } },
                    { text: i18nc("@action:button highlight cells", "Between…"), icon: "distribute-horizontal-x", rule: { operator: 6, second: "100" } },
                    { text: i18nc("@action:button highlight cells", "Containing…"), icon: "draw-text", rule: { operator: 22, first: "" } },
                    { text: i18nc("@action:button highlight cells", "Dates…"), icon: "view-calendar", rule: { kind: "date" } },
                    { text: i18nc("@action:button highlight cells", "Highest 10…"), icon: "go-top", rule: { operator: 10, first: "10" } },
                    { text: i18nc("@action:button highlight cells", "Lowest 10…"), icon: "go-bottom", rule: { operator: 11, first: "10", style: "Bad" } },
                    { text: i18nc("@action:button highlight cells", "Above Average…"), icon: "office-chart-line", rule: { operator: 14 } },
                    { text: i18nc("@action:button highlight cells", "Duplicates…"), icon: "edit-copy", rule: { operator: 8, style: "Neutral" } },
                    { text: i18nc("@action:button highlight cells", "By a Formula…"), icon: "insert-math-expression", rule: { kind: "formula", operator: 24, first: "" } },
                    { text: i18nc("@action:button highlight cells", "Errors…"), icon: "data-error", rule: { operator: 18, style: "Error" } }
                ]
                ItemDelegate {
                    required property var modelData
                    text: modelData.text
                    icon.name: modelData.icon
                    Layout.fillWidth: true
                    onClicked: gallery.ask(modelData.rule)
                }
            }
        }
        Heading { text: i18nc("@title:group conditional formatting", "Color scales") }
        GridLayout {
            columns: 6
            rowSpacing: 0
            columnSpacing: 0
            Repeater { model: Office.RuleWords.scales.map(colors => Office.RuleWords.scale(colors)); Rule {} }
        }
        Heading { text: i18nc("@title:group conditional formatting", "Data bars") }
        GridLayout {
            columns: 6
            rowSpacing: 0
            columnSpacing: 0
            Repeater { model: [...Office.RuleWords.bars.map(color => Office.RuleWords.bar(color, false)), ...Office.RuleWords.bars.map(color => Office.RuleWords.bar(color, true))]; Rule {} }
        }
        Heading { text: i18nc("@title:group conditional formatting", "Icon sets") }
        GridLayout {
            columns: 6
            rowSpacing: 0
            columnSpacing: 0
            Repeater { model: Office.RuleWords.icons.map(set => Office.RuleWords.iconSet(set.id)); Rule { implicitWidth: Kirigami.Units.gridUnit * 3 } }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        ItemDelegate {
            text: i18n("Clear from Selected Cells")
            icon.name: "edit-clear"
            Layout.fillWidth: true
            onClicked: { gallery.close(); gallery.calc.clearRules() }
        }
    }
}
