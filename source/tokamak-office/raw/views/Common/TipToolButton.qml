// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// A tool button that says what it does while the pointer rests on it, after
// the desktop's delay: its text, or the ToolTip.text it is given. One that
// hides its tip at times (while its menu is open) gives its own ToolTip.visible.
// One with no text of its own, only an icon, is named by its tip.
ToolButton {
    id: button

    Accessible.name: button.text !== "" ? button.text : button.ToolTip.text

    ToolTip.text: button.text
    // Whether its tip is not only what stands on it.
    readonly property bool telling: button.display === AbstractButton.IconOnly || button.ToolTip.text.replace("…", "") !== button.text.replace("…", "")
    ToolTip.visible: button.hovered && button.telling
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
