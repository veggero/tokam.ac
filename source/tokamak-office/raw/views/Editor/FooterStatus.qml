// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// A word on the document in its footer, its number in bold: "Page <b>8</b> of 20".
// With `clickable` it opens something.
Label {
    id: status

    property string tip
    property bool clickable: false
    signal clicked()

    textFormat: Text.StyledText
    visible: status.text !== ""
    elide: Text.ElideRight
    opacity: status.clickable && hover.hovered ? 0.75 : 1
    activeFocusOnTab: status.clickable
    Accessible.name: status.text.replace(/<[^>]*>/g, "")
    Accessible.role: status.clickable ? Accessible.Button : Accessible.StaticText
    Accessible.onPressAction: status.clicked()
    Keys.onSpacePressed: if (status.clickable) status.clicked()
    Keys.onReturnPressed: if (status.clickable) status.clicked()
    HoverHandler { id: hover; cursorShape: status.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { enabled: status.clickable; onTapped: status.clicked() }
    ToolTip.text: status.tip
    ToolTip.visible: hover.hovered && status.tip !== ""
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
