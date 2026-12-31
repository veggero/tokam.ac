// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The name column of one settings row: muted, right-aligned against the
// value, as wide as the panel's shared column; or on a line above the value,
// where its row asks (`namesAbove`). An elided name gets a tooltip.
Label {
    id: root

    objectName: "settingLabel"
    property real columnWidth: Office.SettingStyle.panelOf(root)?.settingLabelColumnWidth ?? 0
    // On a line of its own above its value, as a row puts it in a narrow
    // panel: across the row, from the left, as wide as the value under it.
    readonly property bool above: !!parent && parent.namesAbove === true
    // Beside a value of several lines, the height of its first one, which
    // the name sits against; 0 to be centred on the value.
    property real firstLine: 0

    readonly property real besideWidth: columnWidth > 0 ? columnWidth : Office.SettingStyle.labelWidth
    Layout.preferredWidth: root.above ? -1 : root.besideWidth
    Layout.minimumWidth: root.above ? 0 : root.besideWidth
    Layout.maximumWidth: root.above ? Number.POSITIVE_INFINITY : root.besideWidth
    Layout.fillWidth: root.above
    Layout.columnSpan: root.above ? parent.columns : 1
    Layout.alignment: root.firstLine > 0 && !root.above ? Qt.AlignTop : 0
    Layout.preferredHeight: root.firstLine > 0 && !root.above ? root.firstLine : -1
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignLeft
    color: Kirigami.Theme.disabledTextColor
    elide: Text.ElideRight

    HoverHandler { id: hoverHandler }
    ToolTip.text: root.text
    ToolTip.visible: root.truncated && hoverHandler.hovered
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
