// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The colors the document is made of, and those of its theme, one click away.
Row {
    id: row

    property Office.OfficeDocument document: Office.Editing.document
    // The one there is, or -1.
    property int current: -1
    signal picked(int color)

    // Those it uses, the most used first; then white, black and the theme's own six. As many as fit.
    property var used: []
    readonly property var colors: {
        const theme = (row.document?.palettes.ThemeColors?.[0] ?? []).map(color => ({ name: color.Name, value: parseInt(color.Value, 16) }))
        const known = theme.length ? theme : [["White", 0xffffff], ["Black", 0]].map(([name, value]) => ({ name: name, value: value }))
        const all = [...row.used.map(value => known.find(one => one.value === value) ?? ({ name: row.written(value), value: value })), ...known]
        return all.filter((one, at) => all.findIndex(other => other.value === one.value) === at)
    }
    function written(color) { return "#" + color.toString(16).padStart(6, "0") }
    readonly property int side: Math.round(Kirigami.Units.gridUnit * 1.55)
    spacing: Kirigami.Units.smallSpacing * 2

    Repeater {
        model: {
            const room = Math.max(1, Math.floor((row.width + row.spacing) / (row.side + row.spacing)))
            // The one there is always shows, in the last place if it comes after.
            const at = row.colors.findIndex(one => one.value === row.current)
            return at < room ? row.colors.slice(0, room) : [...row.colors.slice(0, room - 1), row.colors[at]]
        }
        Rectangle {
            id: swatch
            required property var modelData
            readonly property bool on: swatch.modelData.value === row.current
            width: row.side
            height: row.side
            radius: width / 2
            color: row.written(swatch.modelData.value)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: swatch.modelData.name
            Accessible.checked: swatch.on
            Keys.onSpacePressed: row.picked(swatch.modelData.value)
            Keys.onReturnPressed: row.picked(swatch.modelData.value)
            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: Kirigami.Theme.highlightColor
                visible: swatch.on || swatch.activeFocus
                opacity: swatch.on ? 1 : 0.5
            }
            HoverHandler { id: hover }
            TapHandler { onTapped: row.picked(swatch.modelData.value) }
            ToolTip.text: swatch.modelData.name
            ToolTip.visible: hover.hovered
            ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
