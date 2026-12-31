// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// A More button: opens `menu`'s menu under it, held down while that is open.
Office.TipToolButton {
    id: button
    required property Office.MenuLoader menu
    icon.name: "overflow-menu"
    display: AbstractButton.IconOnly
    text: i18n("More")
    down: button.menu.shown || button.pressed
    onClicked: button.menu.load().popup(button, 0, button.height)
    ToolTip.visible: button.hovered && !button.menu.shown
}
