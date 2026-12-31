// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// What can be done with the slides picked.
Menu {
    id: menu

    required property Office.Slides slides
    signal renameAsked()

    Office.MenuEntry { text: menu.slides.masters ? i18nc("@action:inmenu", "New Master") : i18nc("@action:inmenu", "New Slide"); icon.name: "list-add"; onTriggered: menu.slides.add() }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Duplicate"); icon.name: "edit-duplicate"; onTriggered: menu.slides.duplicate() }
    MenuSeparator { visible: !menu.slides.masters; height: visible ? implicitHeight : 0 }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Cut"); icon.name: "edit-cut"; keyAction: "edit.cut"; enabled: menu.slides.removable; onTriggered: menu.slides.cut() }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Copy"); icon.name: "edit-copy"; keyAction: "edit.copy"; onTriggered: menu.slides.copy() }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Paste"); icon.name: "edit-paste"; keyAction: "edit.paste"; enabled: menu.slides.copied; onTriggered: menu.slides.paste() }
    MenuSeparator {}
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Move Up"); icon.name: "arrow-up"; enabled: menu.slides.canMove(-1); onTriggered: menu.slides.move(-1) }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Move Down"); icon.name: "arrow-down"; enabled: menu.slides.canMove(1); onTriggered: menu.slides.move(1) }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Move to Start"); icon.name: "go-top"; enabled: menu.slides.canMove(-1); onTriggered: menu.slides.place(menu.slides.picked, 0) }
    Office.MenuEntry { visible: !menu.slides.masters; text: i18nc("@action:inmenu", "Move to End"); icon.name: "go-bottom"; enabled: menu.slides.canMove(1); onTriggered: menu.slides.place(menu.slides.picked, menu.slides.count) }
    MenuSeparator { visible: !menu.slides.masters; height: visible ? implicitHeight : 0 }
    Office.MenuEntry { text: i18nc("@action:inmenu", "Rename…"); icon.name: "edit-rename"; onTriggered: menu.renameAsked() }
    Office.MenuEntry {
        visible: !menu.slides.masters
        text: menu.slides.hidden ? i18nc("@action:inmenu a slide in the show", "Show in Presentation") : i18nc("@action:inmenu a slide in the show", "Hide in Presentation")
        icon.name: menu.slides.hidden ? "view-visible" : "view-hidden"
        onTriggered: menu.slides.hide(!menu.slides.hidden)
    }
    MenuSeparator {}
    Office.MenuEntry { text: i18nc("@action:inmenu", "Delete"); icon.name: "edit-delete"; enabled: menu.slides.removable; onTriggered: menu.slides.remove() }
}
