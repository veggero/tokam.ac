// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// A new slide after the one edited; its arrow asks for a layout.
Office.CommandMenuButton {
    id: button

    required property Office.Slides slides
    command: "InsertPage"
    split: true
    labelled: true
    label: button.slides.masters ? i18nc("@action:button", "New Master") : i18nc("@action:button", "New Slide")
    tip: button.slides.masters ? i18n("A new master for slides") : i18n("A new slide after this one")
    run: () => button.slides.add()
    popup: Office.LayoutPopover { onPicked: (entry) => button.slides.add(entry.id) }
}
