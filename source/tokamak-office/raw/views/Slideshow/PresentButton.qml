// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// Starts the slide show, at the end of the header; the Presentation tab has the other ways to.
Button {
    highlighted: true
    text: i18nc("@action:button starts the slide show", "Present")
    icon.name: "media-playback-start"
    focusPolicy: Qt.TabFocus
    onClicked: Office.Editing.editor?.kindEditor?.presenter.start()
    ToolTip.text: Office.Keymap.tip(i18n("Present from the first slide"), "slides.present")
    ToolTip.visible: hovered
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
