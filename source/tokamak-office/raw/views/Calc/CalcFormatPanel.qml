// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How the selected cells look: their numbers, where they are written, their style, and the rules they follow.
Office.SidePanel {
    id: panel

    required property Item calc
    readonly property var cells: panel.calc.cells
    readonly property var format: panel.cells.format ?? {}
    readonly property string mixedText: i18nc("the selected cells differ in this", "Mixed")

    component Choice: Office.OptionsCombo {
        property bool mixed: false
        displayText: mixed ? panel.mixedText : displayOptions[storedIndex] || ""
    }

    Office.PanelSection {
        id: numbers
        title: i18nc("@title:group the format of numbers", "Number")
        name: "calc.number"

        readonly property var kinds: [
            { id: "general", text: i18nc("@item:inlistbox a format of numbers", "General") }, { id: "number", text: i18nc("@item:inlistbox a format of numbers", "Number") },
            { id: "percent", text: i18nc("@item:inlistbox a format of numbers", "Percent") }, { id: "currency", text: i18nc("@item:inlistbox a format of numbers", "Currency") },
            { id: "date", text: i18nc("@item:inlistbox a format of numbers", "Date") }, { id: "time", text: i18nc("@item:inlistbox a format of numbers", "Time") },
            { id: "datetime", text: i18nc("@item:inlistbox a format of numbers", "Date and time") }, { id: "scientific", text: i18nc("@item:inlistbox a format of numbers", "Scientific") },
            { id: "fraction", text: i18nc("@item:inlistbox a format of numbers", "Fraction") }, { id: "boolean", text: i18nc("@item:inlistbox a format of numbers", "True or false") },
            { id: "text", text: i18nc("@item:inlistbox a format of numbers", "Text") }
        ]
        readonly property string kind: panel.format.kind ?? ""
        readonly property bool digits: ["general", "number", "percent", "currency", "scientific"].includes(numbers.kind) || (numbers.kind === "custom" && /[0#]/.test(panel.format.code))
        function setFormat(call, title) { panel.calc.setFormat(call, title) }

        Office.SettingRow {
            label: i18nc("@label:listbox", "Format")
            Choice {
                options: numbers.kinds.map(kind => kind.text)
                storedIndex: numbers.kinds.findIndex(kind => kind.id === numbers.kind)
                mixed: panel.cells.format === null
                displayText: mixed ? panel.mixedText : numbers.kind === "custom" ? i18nc("@item:inlistbox a format of numbers", "Custom") : displayOptions[storedIndex] || ""
                onActivated: (index) => numbers.setFormat({ kind: numbers.kinds[index].id }, i18n("Number Format"))
            }
        }
        Office.SettingRow {
            id: written
            visible: ["currency", "date", "time", "datetime", "fraction"].includes(numbers.kind)
            label: i18nc("@label:listbox the way a date, a currency… is written", "Written as")
            Office.OfficeQuery { id: wayQuery; document: panel.calc.document; script: "calc.formats"; arguments: ({ kind: numbers.kind }); follows: Office.OfficeQuery.Nothing; active: written.visible }
            Choice {
                readonly property var ways: wayQuery.value ?? []
                options: ways.map(way => way.text)
                storedIndex: ways.findIndex(way => way.code === panel.format.code)
                displayText: panel.format.example ?? ""
                onRefresh: wayQuery.refresh()
                onActivated: (index) => numbers.setFormat({ code: ways[index].code }, i18n("Number Format"))
            }
        }
        Office.SettingRow {
            visible: numbers.digits
            label: i18nc("@label:spinbox digits after the point", "Decimals")
            Office.DraggableValueBox {
                Layout.fillWidth: true
                implicitHeight: Office.SettingStyle.fieldHeight
                from: 0
                to: 20
                format: ({ integer: true, decimals: 0, step: 1 })
                value: panel.format.decimals ?? 0
                textOf: numbers.kind === "general" ? (value) => value === (panel.format.decimals ?? 0) ? i18nc("as many decimals as a number has", "As needed") : String(Math.round(value)) : null
                valueOf: numbers.kind === "general" ? (text) => parseInt(text) : null
                onValueEdited: (value) => numbers.setFormat({ change: { decimals: Math.round(value) } }, i18n("Decimals"))
            }
        }
        Office.SettingRow {
            label: i18nc("@label:textbox the code of a number format", "Code")
            TextField {
                id: code
                Layout.fillWidth: true
                property bool refused: false
                font.family: "monospace"
                placeholderText: panel.cells.format === null ? panel.mixedText : ""
                color: refused ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                ToolTip.text: refused ? i18n("This is not a number format") : text
                ToolTip.visible: hovered && (refused || contentWidth > width)
                ToolTip.delay: refused ? 0 : Kirigami.Units.toolTipDelay
                function show() { text = panel.format.code ?? ""; refused = false; cursorPosition = 0 }
                Connections { target: panel; function onCellsChanged() { if (!code.activeFocus) code.show() } }
                Component.onCompleted: show()
                onTextEdited: refused = false
                onAccepted: panel.calc.setFormat({ code: text }, i18n("Number Format"), (done) => { if (!(refused = !done)) panel.calc.view.forceActiveFocus() })
                onActiveFocusChanged: if (!activeFocus && !refused) show()
                Keys.onEscapePressed: { show(); panel.calc.view.forceActiveFocus() }
            }
        }
        Office.SwitchSetting {
            visible: numbers.digits && numbers.kind !== "scientific"
            text: i18nc("@option:check", "Thousands separator")
            on: panel.format.thousands ?? false
            onAsked: (wanted) => numbers.setFormat({ change: { thousands: wanted } }, text)
        }
        Office.SwitchSetting {
            visible: numbers.digits
            text: i18nc("@option:check numbers under zero", "Negative in red")
            on: panel.format.red ?? false
            onAsked: (wanted) => numbers.setFormat({ change: { red: wanted } }, text)
        }
    }

    Office.PanelSection {
        id: alignment
        title: i18nc("@title:group", "Alignment")
        name: "calc.alignment"
        readonly property var across: ["LEFT", "CENTER", "RIGHT", "BLOCK"]
        readonly property var along: [1, 2, 3]
        // Pressed again, a side is no longer asked for: LibreOffice's own for words and numbers.
        function press(name, value, now, otherwise, title) { panel.calc.setCells({ [name]: value === now ? otherwise : value }, title) }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 1.5
            Office.JoinedButtons {
                Layout.fillWidth: true
                fill: true
                model: [{ icon: "format-justify-left", tip: i18nc("@info:tooltip", "Align Left") }, { icon: "format-justify-center", tip: i18nc("@info:tooltip", "Center") }, { icon: "format-justify-right", tip: i18nc("@info:tooltip", "Align Right") }, { icon: "format-justify-fill", tip: i18nc("@info:tooltip", "Justify") }]
                currentIndex: alignment.across.indexOf(panel.cells.horizontal)
                onActivated: (index) => alignment.press("HoriJustify", alignment.across[index], panel.cells.horizontal, "STANDARD", i18n("Horizontal Alignment"))
            }
            Office.JoinedButtons {
                Layout.fillWidth: true
                fill: true
                model: [{ icon: "align-vertical-top", tip: i18nc("@info:tooltip", "Align Top") }, { icon: "align-vertical-center", tip: i18nc("@info:tooltip", "Center Vertically") }, { icon: "align-vertical-bottom", tip: i18nc("@info:tooltip", "Align Bottom") }]
                currentIndex: panel.cells.vertical === 0 ? 2 : alignment.along.indexOf(panel.cells.vertical)
                onActivated: (index) => alignment.press("VertJustify", alignment.along[index], panel.cells.vertical, 0, i18n("Vertical Alignment"))
            }
        }
        Office.SettingRow {
            label: i18nc("@label:spinbox space between a cell's side and its text", "Indent")
            Office.LengthField {
                Layout.fillWidth: true
                from: 0
                to: 200
                length: panel.cells.indent ?? 0
                mixed: panel.cells.indent === null
                onLengthEdited: (length) => panel.calc.setCells(panel.cells.horizontal === "STANDARD" || panel.cells.horizontal === "CENTER" ? { HoriJustify: "LEFT", ParaIndent: Math.max(0, length) } : { ParaIndent: Math.max(0, length) }, i18n("Indent"))
            }
        }
        Office.SettingRow {
            label: i18nc("@label:spinbox the turn of a cell's text", "Rotation")
            Office.DraggableValueBox {
                Layout.fillWidth: true
                implicitHeight: Office.SettingStyle.fieldHeight
                from: -180
                to: 180
                format: ({ unit: "°", decimals: 0, step: 15, integer: true })
                // LibreOffice's go from 0 to 360.
                value: { const turn = (panel.cells.turned ?? 0) / 100; return turn > 180 ? turn - 360 : turn }
                mixed: panel.cells.turned === null
                onValueEdited: (value) => panel.calc.setCells({ RotateAngle: Math.round((value + 360) % 360) * 100 }, i18n("Rotation"))
            }
        }
        Office.SwitchSetting { text: i18nc("@option:check", "Wrap text"); on: panel.cells.wrapped ?? false; onAsked: (wanted) => panel.calc.setCells({ IsTextWrapped: wanted }, text) }
        Office.SwitchSetting { text: i18nc("@option:check", "Shrink to fit"); on: panel.cells.shrunk ?? false; onAsked: (wanted) => panel.calc.setCells({ ShrinkToFit: wanted }, text) }
        Office.SwitchSetting { text: i18nc("@option:check one letter under the other", "Stacked letters"); on: panel.cells.stacked === "STACKED"; onAsked: (wanted) => panel.calc.setCells({ Orientation: wanted ? "STACKED" : "STANDARD" }, text) }
        Office.SwitchSetting {
            Office.OfficeCommand { id: merging; document: panel.calc.document; name: "ToggleMergeCells" }
            text: i18nc("@option:check", "Merge cells")
            enabled: merging.enabled
            on: panel.cells.merged ?? false
            onAsked: merging.trigger()
        }
    }

    Office.CellStyleSection { calc: panel.calc }
    Office.RulesSection { calc: panel.calc }
}
