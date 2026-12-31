// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The rules of conditional formatting on the selected cells, then the others of the sheet.
Office.PanelSection {
    id: section

    required property Item calc
    readonly property var here: section.calc.rules.filter(rule => rule.here)
    readonly property var elsewhere: section.calc.rules.filter(rule => !rule.here)

    title: i18nc("@title:group", "Conditional Formatting")
    name: "calc.rules"
    buttons: Office.MiniButton {
        id: add
        icon.name: "list-add"
        tip: i18n("New Conditional Formatting")
        onClicked: gallery.load().open()
        Office.MenuLoader {
            id: gallery
            sourceComponent: Office.ConditionGallery { calc: section.calc; parent: add; y: add.height; x: add.width - width }
        }
    }

    Office.MenuLoader {
        id: ruleMenu
        property var rule: ({})
        function openFor(rule) { ruleMenu.rule = rule; ruleMenu.load().popup() }
        sourceComponent: Menu {
            MenuItem { text: i18nc("@action:inmenu a rule", "Edit…"); icon.name: "document-edit"; onTriggered: section.calc.askRule(ruleMenu.rule, ruleMenu.rule) }
            MenuItem { text: i18nc("@action:inmenu", "Go to Its Cells"); icon.name: "edit-select"; onTriggered: section.calc.goTo(ruleMenu.rule.cells) }
            MenuSeparator {}
            MenuItem { text: i18nc("@action:inmenu a rule", "Delete"); icon.name: "edit-delete"; onTriggered: section.calc.removeRule(ruleMenu.rule) }
        }
    }

    component Card: Frame {
        id: card
        required property var modelData
        Layout.fillWidth: true
        padding: 0
        contentItem: ItemDelegate {
            id: row
            text: Office.RuleWords.describe(card.modelData)
            Accessible.description: card.modelData.cells
            onClicked: section.calc.askRule(card.modelData, card.modelData)
            Keys.onDeletePressed: section.calc.removeRule(card.modelData)
            Keys.onMenuPressed: ruleMenu.openFor(card.modelData)
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: ruleMenu.openFor(card.modelData) }
            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing
                ColumnLayout {
                    spacing: 0
                    Layout.fillWidth: true
                    Label { text: row.text; elide: Text.ElideRight; textFormat: Text.PlainText; Layout.fillWidth: true }
                    Office.MutedLabel { text: card.modelData.cells; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
                }
                Office.MiniButton {
                    icon.name: "edit-delete"
                    tip: i18nc("@info:tooltip a rule", "Delete")
                    opacity: row.hovered || activeFocus ? 1 : 0
                    onClicked: section.calc.removeRule(card.modelData)
                }
                Office.RuleSample { rule: card.modelData; styles: section.calc.styles }
            }
        }
    }

    Repeater { model: section.here; Card {} }
    Office.MutedLabel {
        visible: section.elsewhere.length > 0
        text: section.here.length > 0 ? i18n("Elsewhere in the sheet") : i18n("In other cells of the sheet")
        font: Kirigami.Theme.smallFont
        Layout.topMargin: section.here.length > 0 ? Kirigami.Units.smallSpacing : 0
    }
    Repeater { model: section.elsewhere; Card {} }
    Office.MutedLabel {
        visible: section.calc.rules.length === 0
        text: i18n("Cells can look different by what is in them")
        font: Kirigami.Theme.smallFont
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
}
