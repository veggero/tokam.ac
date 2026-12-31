// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Makes a rule of conditional formatting, or changes one.
Office.QuestionDialog {
    id: dialog

    required property Item calc
    property var rule: Office.RuleWords.start("value")
    // { format, entry } of the one it changes.
    property var place: null
    property bool refused: false
    readonly property var operation: Office.RuleWords.operatorOf(dialog.rule.operator)
    readonly property bool styled: ["value", "formula", "date"].includes(dialog.rule.kind)

    function set(values) { dialog.rule = Object.assign({}, dialog.rule, values) }
    function setStop(index, stop) { dialog.set({ stops: dialog.rule.stops.map((old, i) => i === index ? stop : old) }) }
    function ask(rule, place, cells) {
        dialog.rule = Object.assign(Office.RuleWords.start("value"), rule)
        dialog.place = place
        dialog.refused = false
        cellsField.text = cells
        dialog.open()
    }
    function save() {
        const call = { rule: dialog.rule, cells: cellsField.text, title: dialog.place ? i18nc("a step of Undo", "Edit Conditional Formatting") : i18nc("a step of Undo", "Conditional Formatting") }
        dialog.calc.document.call("rules.setRule", Object.assign(call, dialog.place ?? {}), (done) => {
            dialog.refused = !done
            if (!done) return cellsField.forceActiveFocus()
            dialog.close()
            dialog.calc.refresh()
        })
    }

    parent: Overlay.overlay
    title: dialog.place ? i18nc("@title:window", "Edit Conditional Formatting") : i18nc("@title:window", "New Conditional Formatting")
    onOpened: {
        const field = firstField.visible ? firstField : cellsField
        field.forceActiveFocus()
        field.selectAll()
    }
    onClosed: dialog.calc.view.forceActiveFocus()
    lead: applying
    customFooterActions: [
        Kirigami.Action {
            id: applying
            text: dialog.place ? i18nc("@action:button", "Apply") : i18nc("@action:button", "Add")
            icon.name: dialog.place ? "dialog-ok-apply" : "list-add"
            enabled: cellsField.text.trim() !== "" && (dialog.rule.kind !== "formula" || dialog.rule.first !== "") && (dialog.rule.kind !== "value" || dialog.operation.values < 1 || dialog.rule.first !== "") && (dialog.rule.kind !== "value" || dialog.operation.values < 2 || dialog.rule.second !== "")
            onTriggered: dialog.save()
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: dialog.close()
        }
    ]

    component Field: TextField {
        Layout.fillWidth: true
        onAccepted: if (applying.enabled) dialog.save()
    }

    ColumnLayout {
        id: body
        // The rows line up on this column.
        property real settingLabelColumnWidth: Kirigami.Units.gridUnit * 5
        readonly property bool settingLabelsAbove: false
        spacing: Kirigami.Units.smallSpacing * 2

        Office.SettingRow {
            label: i18nc("@label:textbox where a rule holds", "Cells")
            Field {
                id: cellsField
                placeholderText: "B2:B20"
                onTextEdited: dialog.refused = false
            }
        }
        Label {
            visible: dialog.refused
            Layout.leftMargin: body.settingLabelColumnWidth + Office.SettingStyle.columnGap
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18n("There are no such cells in this sheet")
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.negativeTextColor
        }
        Office.SettingRow {
            label: i18nc("@label:listbox what a rule goes by", "Rule")
            Office.OptionsCombo {
                options: Office.RuleWords.kinds.map(kind => kind.text)
                storedIndex: Office.RuleWords.kinds.findIndex(kind => kind.id === dialog.rule.kind)
                onActivated: (index) => {
                    const kind = Office.RuleWords.kinds[index].id
                    if (kind !== dialog.rule.kind) dialog.rule = Object.assign(Office.RuleWords.start(kind), dialog.styled ? { style: dialog.rule.style } : {})
                }
            }
        }

        Office.SettingRow {
            visible: dialog.rule.kind === "value"
            label: i18nc("@label:listbox when a cell's value…", "When it")
            Office.OptionsCombo {
                options: Office.RuleWords.operators.map(one => one.text)
                storedIndex: Office.RuleWords.operators.indexOf(dialog.operation)
                onActivated: (index) => dialog.set({ operator: Office.RuleWords.operators[index].id })
            }
        }
        Office.SettingRow {
            visible: dialog.rule.kind === "formula" || (dialog.rule.kind === "value" && dialog.operation.values > 0)
            label: dialog.rule.kind === "formula" ? i18nc("@label:textbox", "Formula") : i18nc("@label:textbox", "Value")
            Field {
                id: firstField
                text: dialog.rule.first ?? ""
                placeholderText: dialog.rule.kind === "formula" ? "A1>B1" : i18nc("@info:placeholder", "A number, some words or a cell")
                onTextEdited: dialog.set({ first: text })
            }
            Label { visible: secondField.visible; text: i18nc("between one value and another", "and") }
            Field {
                id: secondField
                visible: dialog.rule.kind === "value" && dialog.operation.values > 1
                text: dialog.rule.second ?? ""
                onTextEdited: dialog.set({ second: text })
            }
        }
        Office.SettingRow {
            visible: dialog.rule.kind === "date"
            label: i18nc("@label:listbox when a date is…", "When it is")
            Office.OptionsCombo {
                options: Office.RuleWords.dates
                storedIndex: dialog.rule.date ?? 0
                onActivated: (index) => dialog.set({ date: index })
            }
        }
        Office.SettingRow {
            visible: dialog.styled
            label: i18nc("@label:listbox the cell style a rule gives", "Style")
            Office.OptionsCombo {
                options: dialog.calc.styles.map(style => style.text)
                storedIndex: dialog.calc.styles.findIndex(style => style.name === dialog.rule.style)
                onActivated: (index) => dialog.set({ style: dialog.calc.styles[index].name })
            }
            Office.RuleSample { rule: dialog.rule; styles: dialog.calc.styles; Layout.fillWidth: false; visible: dialog.styled }
        }

        Office.SettingRow {
            visible: dialog.rule.kind === "scale"
            label: i18nc("@label", "Colors")
            Office.JoinedButtons {
                model: [{ text: i18nc("@option:radio of a color scale", "Two") }, { text: i18nc("@option:radio of a color scale", "Three") }]
                currentIndex: (dialog.rule.stops?.length ?? 2) - 2
                onActivated: (index) => {
                    const colors = dialog.rule.stops.map(stop => stop.color)
                    if (index === currentIndex) return
                    dialog.rule = Office.RuleWords.scale(index === 0 ? [colors[0], colors[2]] : [colors[0], "#ffeb84", colors[1]])
                }
            }
            Loader { active: dialog.rule.kind === "scale"; Layout.fillWidth: true; sourceComponent: Office.RuleSample { rule: dialog.rule } }
        }
        Office.SettingRow {
            visible: dialog.rule.kind === "icons"
            label: i18nc("@label", "Icons")
            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: dialog.rule.kind === "icons" ? Office.RuleWords.icons : []
                    ToolButton {
                        id: set
                        required property var modelData
                        checked: dialog.rule.set === modelData.id
                        implicitWidth: Kirigami.Units.gridUnit * 4
                        implicitHeight: Office.SettingStyle.fieldHeight
                        Accessible.name: i18n("%1 icons", modelData.icons.length)
                        contentItem: Item { Row { anchors.centerIn: parent; spacing: 1; Repeater { model: set.modelData.icons; Office.RuleIcon { required property var modelData; icon: modelData } } } }
                        onClicked: {
                            const same = modelData.icons.length === dialog.rule.stops.length
                            dialog.set(Object.assign(Office.RuleWords.iconSet(modelData.id), { reversed: dialog.rule.reversed, shown: dialog.rule.shown }, same ? { stops: dialog.rule.stops } : {}))
                        }
                    }
                }
            }
        }
        Repeater {
            model: dialog.styled ? 0 : dialog.rule.stops.length
            Office.SettingRow {
                id: stopRow
                required property int index
                readonly property int count: dialog.rule.stops?.length ?? 0
                readonly property bool iconic: dialog.rule.kind === "icons"
                label: iconic ? "" : index === 0 ? i18nc("@label where a color scale or a data bar begins", "From") : index === count - 1 ? i18nc("@label where a color scale or a data bar ends", "To") : i18nc("@label the middle of a color scale", "Middle")
                // The lowest icon is for what is under the others.
                visible: !(iconic && index === 0)
                Item {
                    visible: stopRow.iconic
                    Layout.preferredWidth: body.settingLabelColumnWidth
                    Layout.fillHeight: true
                    Loader {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        active: stopRow.iconic && stopRow.index < stopRow.count
                        sourceComponent: Row {
                            spacing: Kirigami.Units.smallSpacing
                            Office.RuleIcon {
                                readonly property var icons: Office.RuleWords.icons[dialog.rule.set].icons
                                icon: dialog.rule.reversed ? icons[Math.min(icons.length - 1, stopRow.index)] : icons[Math.max(0, icons.length - 1 - stopRow.index)]
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Label { text: "≥" }
                        }
                    }
                }
                Office.StopRow {
                    Layout.fillWidth: true
                    stop: dialog.rule.stops?.[stopRow.index] ?? { type: "value", value: "" }
                    types: stopRow.iconic ? ["value", "percent", "percentile", "formula"] : dialog.rule.kind === "bar" ? ["auto", ...(stopRow.index > 0 ? ["most"] : []), "value", "percent", "percentile", "formula"]
                        : [stopRow.index === 0 ? "least" : stopRow.index === stopRow.count - 1 ? "most" : "", "value", "percent", "percentile", "formula"]
                    onEdited: (stop) => dialog.setStop(stopRow.index, stop)
                }
            }
        }
        Office.SettingRow {
            visible: dialog.rule.kind === "bar"
            label: i18nc("@label of data bars", "Color")
            Office.ColorField { color: dialog.rule.color ?? ""; onPicked: (color) => dialog.set({ color: color }) }
            Label { text: i18nc("@label the color of data bars under zero", "Under zero") }
            Office.ColorField { color: dialog.rule.negative ?? ""; noneText: i18nc("no color of its own for numbers under zero", "The Same"); onPicked: (color) => dialog.set({ negative: color }) }
            Item { Layout.fillWidth: true }
        }
        Office.SettingRow {
            visible: dialog.rule.kind === "bar"
            label: i18nc("@label:listbox the line data bars start from", "Zero line")
            Office.OptionsCombo {
                options: [i18nc("@item:inlistbox the line data bars start from", "None"), i18nc("@item:inlistbox the line data bars start from", "In the middle"), i18nc("@item:inlistbox the line data bars start from", "Automatic")]
                storedIndex: dialog.rule.axis ?? 2
                onActivated: (index) => dialog.set({ axis: index })
            }
        }
        Office.SwitchSetting { visible: dialog.rule.kind === "bar"; text: i18nc("@option:check of data bars", "Fade out"); on: dialog.rule.gradient ?? false; onAsked: (wanted) => dialog.set({ gradient: wanted }) }
        Office.SwitchSetting { visible: dialog.rule.kind === "icons"; text: i18nc("@option:check of icon sets", "The other way around"); on: dialog.rule.reversed ?? false; onAsked: (wanted) => dialog.set({ reversed: wanted }) }
        Office.SwitchSetting { visible: ["bar", "icons"].includes(dialog.rule.kind); text: i18nc("@option:check of data bars and icons", "Show the values too"); on: dialog.rule.shown ?? true; onAsked: (wanted) => dialog.set({ shown: wanted }) }
    }
}
