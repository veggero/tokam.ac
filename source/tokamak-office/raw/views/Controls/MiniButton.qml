// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A flat icon button sized for the dense rows of the sidebar - a section's
// bypass and menu, a key navigator's arrows - with its tooltip.
Office.TipToolButton {
    id: root

    property string tip
    // 16px icons by default; `small` for the 12px of a secondary action.
    property bool small: false

    display: AbstractButton.IconOnly
    readonly property int iconSize: root.small ? Math.round(Kirigami.Units.iconSizes.small * 0.75) : Kirigami.Units.iconSizes.small
    icon.width: root.iconSize
    icon.height: root.iconSize
    icon.color: Kirigami.Theme.disabledTextColor
    padding: Math.round(Kirigami.Units.smallSpacing * 0.75)
    // The icon and its padding, under the style's minimum for a tool button.
    implicitWidth: root.iconSize + leftPadding + rightPadding
    implicitHeight: root.iconSize + topPadding + bottomPadding
    // However small it draws, the pointer finds it over at least 24 px square.
    containmentMask: Item {
        x: Math.min(0, (root.width - width) / 2)
        y: Math.min(0, (root.height - height) / 2)
        width: Math.max(24, root.width)
        height: Math.max(24, root.height)
    }

    Accessible.name: root.tip
    ToolTip.text: root.tip
    ToolTip.visible: root.hovered && root.tip !== ""
}
