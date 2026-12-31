// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The styles, and the paragraph the caret is in.
Office.SidePanel {
    id: panel

    required property Item writer
    readonly property var place: panel.writer.place
    function set(values, title) { panel.writer.setParagraph(values, title) }

    Office.StyleSection { writer: panel.writer }

    Office.PanelSection {
        title: i18nc("@title:group of a paragraph", "Spacing")
        name: "writer.spacing"

        Office.SettingRow {
            id: line
            label: i18nc("@label:listbox the space between lines", "Line")
            // LibreOffice's: 0 a share of the font's, 1 at least, 2 added between, 3 fixed.
            readonly property int mode: panel.place.line?.Mode ?? 0
            readonly property int amount: panel.place.line?.Height ?? 100
            readonly property var shares: [100, 115, 125, 150, 200]
            readonly property bool share: line.mode === 0
            property bool other: false
            readonly property int index: !line.share ? line.shares.length + (line.mode === 1 ? 1 : line.mode === 2 ? 2 : 3)
                : line.other || !line.shares.includes(line.amount) ? line.shares.length : line.shares.indexOf(line.amount)
            Office.OptionsCombo {
                options: [i18nc("space between lines", "Single"), i18nc("space between lines", "1.15 lines"), i18nc("space between lines", "1.25 lines"), i18nc("space between lines", "1.5 lines"), i18nc("space between lines", "Double"),
                    i18nc("space between lines", "Proportional"), i18nc("space between lines", "At least"), i18nc("space between lines", "Added"), i18nc("space between lines", "Fixed")]
                storedIndex: line.index
                onActivated: (index) => {
                    const count = line.shares.length
                    line.other = index === count
                    if (index < count) panel.set({ ParaLineSpacing: { Mode: 0, Height: line.shares[index] } }, i18n("Line Spacing"))
                    else if (index > count) panel.set({ ParaLineSpacing: { Mode: index - count, Height: index - count === 2 ? 100 : 500 } }, i18n("Line Spacing"))
                }
            }
            Office.DraggableValueBox {
                visible: line.share && line.index === line.shares.length
                implicitHeight: Office.SettingStyle.fieldHeight
                Layout.fillWidth: true
                from: 10
                to: 500
                format: ({ unit: "%", decimals: 0, step: 5 })
                value: line.amount
                onValueEdited: (value) => panel.set({ ParaLineSpacing: { Mode: 0, Height: Math.round(value) } }, i18n("Line Spacing"))
            }
            Office.LengthField {
                visible: !line.share
                Layout.fillWidth: true
                length: line.amount
                onLengthEdited: (length) => panel.set({ ParaLineSpacing: { Mode: line.mode, Height: Math.max(0, length) } }, i18n("Line Spacing"))
            }
        }
        Office.SettingRow {
            label: i18nc("@label space over and under a paragraph", "Above, below")
            Office.LengthField { Layout.fillWidth: true; from: 0; to: 10000; length: panel.place.above ?? 0; mixed: panel.place.above === null; onLengthEdited: (length) => panel.set({ ParaTopMargin: length }, i18n("Space Above")) }
            Office.LengthField { Layout.fillWidth: true; from: 0; to: 10000; length: panel.place.below ?? 0; mixed: panel.place.below === null; onLengthEdited: (length) => panel.set({ ParaBottomMargin: length }, i18n("Space Below")) }
        }
        Office.SettingRow {
            label: i18nc("@label space at the sides of a paragraph", "Left, right")
            Office.LengthField { Layout.fillWidth: true; length: panel.place.left ?? 0; onLengthEdited: (length) => panel.set({ ParaLeftMargin: length }, i18n("Indent")) }
            Office.LengthField { Layout.fillWidth: true; length: panel.place.right ?? 0; onLengthEdited: (length) => panel.set({ ParaRightMargin: length }, i18n("Indent")) }
        }
        Office.SettingRow {
            label: i18nc("@label how far in the first line of a paragraph starts", "First line")
            Office.LengthField { Layout.fillWidth: true; length: panel.place.firstLine ?? 0; mixed: panel.place.firstLine === null; onLengthEdited: (length) => panel.set({ ParaFirstLineIndent: length }, i18n("First Line")) }
        }
    }

    Office.PanelSection {
        title: i18nc("@title:group how a paragraph is broken in lines and pages", "Text Flow")
        name: "writer.flow"
        Office.SwitchSetting { text: i18n("Hyphenate"); on: panel.place.hyphenate ?? false; onAsked: (wanted) => panel.set({ ParaIsHyphenation: wanted }, text) }
        Office.SwitchSetting { text: i18n("Keep with next paragraph"); on: panel.place.keepWithNext ?? false; onAsked: (wanted) => panel.set({ ParaKeepTogether: wanted }, text) }
        Office.SwitchSetting { text: i18n("Do not split over pages"); on: panel.place.keepTogether ?? false; onAsked: (wanted) => panel.set({ ParaSplit: !wanted }, text) }
        Office.SwitchSetting { text: i18n("Orphan and widow control"); on: (panel.place.orphans ?? 0) > 0; onAsked: (wanted) => panel.set({ ParaOrphans: wanted ? 2 : 0, ParaWidows: wanted ? 2 : 0 }, text) }
    }

    Office.PanelSection {
        title: i18nc("@title:group", "Language")
        name: "writer.language"
        Office.OptionsCombo {
            readonly property var codes: ["zxx", ...panel.writer.languages, ...(panel.writer.language === "zxx" || panel.writer.language === "" || panel.writer.languages.includes(panel.writer.language) ? [] : [panel.writer.language])]
            options: codes
            displayOptions: codes.map(code => code === "zxx" ? i18nc("@item:inlistbox no language", "None") : Office.Languages.name(code))
            storedIndex: codes.indexOf(panel.writer.language)
            onActivated: (index) => panel.set({ CharLocale: codes[index] }, i18n("Language"))
        }
    }
}
