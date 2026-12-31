// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// A button of the footer that shows and hides a panel, down while it is shown.
ToolButton {
    id: toggle

    property bool compact: false
    property bool on: false
    // What the panel holds.
    property string description
    readonly property string tip: [toggle.compact ? "<b>" + toggle.text + "</b>" : "", toggle.description].filter(line => line !== "").join("<br>")

    // Breeze draws only a checkable one as checked.
    checkable: toggle.on
    checked: toggle.on
    onClicked: toggle.checked = Qt.binding(() => toggle.on)
    display: toggle.compact ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon
    // Tab reaches it; a click leaves the focus in the document.
    focusPolicy: Qt.TabFocus
    Accessible.checkable: true
    Accessible.description: toggle.tip
    ToolTip.text: toggle.tip
    ToolTip.visible: toggle.hovered && toggle.tip !== ""
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
