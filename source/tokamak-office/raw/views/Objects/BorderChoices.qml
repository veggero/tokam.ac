// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The borders of the selected cells and the line they are drawn with, for BordersMenu and for a panel.
ColumnLayout {
    id: root

    property bool active: true
    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property var borders: query.value ?? {}
    Office.OfficeQuery { id: query; document: root.document; script: "borders.borders"; active: root.active }

    // Whether all the lines of a group are there: those between cells are only told apart where there are several.
    function has(group) { return group.id !== "none" && group.lines.every(line => !!root.borders[line]) }
    // Drawing what is there already takes it away, unless the line is another one.
    function draw(group) {
        const now = root.borders[group.lines[0]], pen = Office.BorderPen.line
        const same = root.has(group) && now.style === pen.style && Math.abs(now.width - pen.width) < 4 && now.color === pen.color
        root.give(group, group.id === "none" || same ? null : pen)
        if (group.id !== "none") Office.BorderPen.last = group
    }
    function give(group, line) {
        const expected = {}
        for (const side of group.lines) expected[side] = line
        query.expect(expected)
        root.document.call("borders.setBorders", { lines: group.lines, line: line, title: i18nc("a step of Undo", "Borders") }, () => query.refresh())
    }

    spacing: Kirigami.Units.smallSpacing

    GridLayout {
        Layout.fillWidth: true
        columns: 6
        rowSpacing: 2
        columnSpacing: 2
        Repeater {
            model: Office.BorderPen.groups
            Office.ToggleButton {
                required property var modelData
                visible: root.borders.diagonals !== false || !["falling", "rising"].includes(modelData.id)
                Layout.fillWidth: true
                icon.name: "format-border-set-" + modelData.icon
                display: AbstractButton.IconOnly
                text: modelData.text
                ToolTip.text: text
                on: root.has(modelData)
                onClicked: root.draw(modelData)
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        rowSpacing: 2
        columnSpacing: 2
        Repeater {
            model: Office.BorderPen.styles
            Office.ToggleButton {
                id: sample
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.6
                implicitHeight: Office.SettingStyle.fieldHeight
                text: modelData.text
                ToolTip.text: text
                // By its values: a model hands out copies, never the entry itself.
                on: Office.BorderPen.style.style === modelData.style && Office.BorderPen.style.width === modelData.width
                onClicked: Office.BorderPen.style = modelData
                contentItem: Office.BorderSample { line: sample.modelData; color: Kirigami.Theme.textColor }
            }
        }
    }
    RowLayout {
        spacing: Kirigami.Units.smallSpacing
        Label { text: i18nc("@label of a border", "Line color"); Layout.leftMargin: Kirigami.Units.largeSpacing }
        Office.ColorField { color: Office.BorderPen.color; onPicked: (color) => Office.BorderPen.color = color }
    }
}
