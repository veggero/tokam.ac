// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How the headings of a text are numbered: one of a few ways, and what each level has of its own.
Office.AnswerWindow {
    id: root

    property Office.OfficeDocument document: null
    title: i18nc("@title:window", "Heading Numbering")

    // A level: { kind, before, after, shown, from, style }, `kind` being one of LibreOffice's kinds of numbers.
    property var levels: []
    property int at: 0
    readonly property var level: root.levels[root.at] ?? ({ kind: root.none, before: "", after: "", shown: 1, from: 1, style: "" })

    readonly property int none: 5
    readonly property var kinds: [
        { id: 5, text: i18nc("a level of headings has no number", "None") }, { id: 4, text: "1, 2, 3" }, { id: 64, text: "01, 02, 03" }, { id: 0, text: "A, B, C" }, { id: 1, text: "a, b, c" },
        { id: 2, text: "I, II, III" }, { id: 3, text: "i, ii, iii" },
    ]
    function number(kind, value) {
        const roman = () => [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
            .reduce((text, [worth, letters]) => { while (value >= worth) { text += letters; value -= worth } return text }, "")
        const letter = () => String.fromCharCode(65 + (value - 1) % 26).repeat(Math.ceil(value / 26))
        return kind === root.none ? "" : kind === 0 ? letter() : kind === 1 ? letter().toLowerCase() : kind === 2 ? roman() : kind === 3 ? roman().toLowerCase() : kind === 64 ? String(value).padStart(2, "0") : String(value)
    }
    // The number the first heading of a level has.
    function label(levels, index) {
        const level = levels[index]
        if (level.kind === root.none) return ""
        const numbers = levels.slice(index + 1 - level.shown, index + 1).filter(l => l.kind !== root.none).map(l => root.number(l.kind, l.from))
        return level.before + numbers.join(".") + level.after
    }

    readonly property var ways: {
        const way = (make) => Array.from({ length: 10 }, (_, i) => Object.assign({ kind: 4, before: "", after: "", shown: 1, from: 1 }, make(i)))
        return [
            way(() => ({ kind: root.none })),
            way(i => ({ shown: i + 1 })),
            way(i => ({ shown: i + 1, after: "." })),
            way(i => i === 0 ? { before: i18nc("before the number of a heading, with its space", "Chapter ") } : { shown: i + 1 }),
            way(i => ({ kind: [2, 0, 4, 1, 3][i % 5], after: "." })),
            way(i => ({ kind: [4, 1, 3][i % 3], after: i % 3 === 1 ? ")" : "." })),
        ]
    }
    function same(way) { return root.levels.length > 0 && root.levels.every((level, i) => ["kind", "before", "after", "shown", "from"].every(name => way[i][name] === level[name])) }
    function change(values) { root.levels = root.levels.map((level, i) => i === root.at ? Object.assign({}, level, values) : level) }

    function ask() {
        root.document.call("writer.headingNumbers", {}, levels => {
            root.levels = levels
            root.at = 0
            root.open()
        })
    }
    onAccepted: root.document.call("writer.setHeadingNumbers", { levels: root.levels })

    contents: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing * 2

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing
            uniformCellWidths: true
            Repeater {
                model: root.ways
                ItemDelegate {
                    id: way
                    required property var modelData
                    readonly property bool numbered: modelData[0].kind !== root.none
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    highlighted: root.same(modelData)
                    readonly property color ink: way.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    focusPolicy: Qt.StrongFocus
                    Accessible.name: numbered ? [0, 1, 2].map(i => root.label(modelData, i)).join(", ") : i18n("No numbers")
                    onClicked: root.levels = root.levels.map((level, i) => Object.assign({}, level, modelData[i]))
                    contentItem: Column {
                        spacing: 2
                        Repeater {
                            model: 3
                            Label {
                                required property int index
                                text: (way.numbered ? root.label(way.modelData, index) + "  " : "") + i18nc("the words of a heading in an example", "Heading")
                                leftPadding: index * Kirigami.Units.largeSpacing
                                color: way.ink
                                font.bold: index === 0
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize * (1.05 - index * 0.08)
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.largeSpacing * 2

            Office.DialogWell {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                Layout.preferredHeight: list.contentHeight + 2
                Layout.minimumHeight: Kirigami.Units.gridUnit * 10
                Layout.fillWidth: true
                Layout.fillHeight: true
                ListView {
                    id: list
                    clip: true
                    model: root.levels
                    currentIndex: root.at
                    activeFocusOnTab: true
                    keyNavigationEnabled: false
                    Keys.onUpPressed: root.at = Math.max(0, root.at - 1)
                    Keys.onDownPressed: root.at = Math.min(count - 1, root.at + 1)
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                    delegate: ItemDelegate {
                        id: row
                        required property var modelData
                        required property int index
                        width: ListView.view.width - (ListView.view.ScrollBar.vertical?.visible ? 1 : 0)
                        highlighted: index === root.at
                        readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        focusPolicy: Qt.NoFocus
                        text: modelData.style
                        onClicked: { root.at = index; list.forceActiveFocus(Qt.MouseFocusReason) }
                        contentItem: RowLayout {
                            Label { Layout.fillWidth: true; text: row.text; color: row.ink; elide: Text.ElideRight }
                            Label { text: root.label(root.levels, row.index); color: row.ink; opacity: 0.75 }
                        }
                    }
                }
            }

            GridLayout {
                Layout.alignment: Qt.AlignTop
                columns: 2
                rowSpacing: Office.SettingStyle.rowGap
                columnSpacing: Office.SettingStyle.columnGap

                Office.SettingLabel { text: i18nc("@label:listbox", "Number") }
                Office.OptionsCombo {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                    options: root.kinds.map(k => k.text)
                    storedIndex: root.kinds.findIndex(k => k.id === root.level.kind)
                    onActivated: (index) => root.change({ kind: root.kinds[index].id })
                }
                Office.SettingLabel { text: i18nc("@label:textbox text before a number", "Before") }
                TextField { id: before; Layout.fillWidth: true; onTextEdited: root.change({ before: text }) }
                Office.SettingLabel { text: i18nc("@label:textbox text after a number", "After") }
                TextField { id: after; Layout.fillWidth: true; onTextEdited: root.change({ after: text }) }
                Office.SettingLabel { text: i18nc("@label:spinbox how many levels a heading's number shows", "Levels shown") }
                SpinBox { id: shown; Layout.fillWidth: true; from: 1; to: root.at + 1; enabled: root.at > 0; onValueModified: root.change({ shown: value }) }
                Office.SettingLabel { text: i18nc("@label:spinbox", "Starts at") }
                SpinBox { id: start; Layout.fillWidth: true; from: 1; to: 999; onValueModified: root.change({ from: value }) }
            }
        }
    }
    // The fields are written in, which ends a binding.
    onLevelChanged: {
        if (before.text !== root.level.before) before.text = root.level.before
        if (after.text !== root.level.after) after.text = root.level.after
        shown.value = root.level.shown
        start.value = root.level.from
    }
}
