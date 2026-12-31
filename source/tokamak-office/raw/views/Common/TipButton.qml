// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// A button that says what it does while the pointer rests on it, after
// the desktop's delay: its text, or the ToolTip.text it is given. One that
// hides its tip at times (while its menu is open) gives its own ToolTip.visible.
Button {
    id: button

    ToolTip.text: button.text
    ToolTip.visible: button.hovered
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
