// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Asks the name of the slide edited, or of the master.
Office.DialogLoader {
    id: root

    required property Office.Slides slides
    host: Office.Editing.editor
    function ask() {
        const dialog = root.load()
        dialog.name = root.slides.now.name ?? ""
        dialog.open()
    }
    readonly property var others: root.slides.all.filter((_, at) => at !== root.slides.current).map(slide => slide.name)
    sourceComponent: Office.SaveNameDialog {
        title: root.slides.masters ? i18nc("@title:window", "Rename Master") : i18nc("@title:window", "Rename Slide")
        confirmText: i18nc("@action:button", "Rename")
        confirmIcon: "edit-rename"
        replaces: false
        store: ({ nameFor: typed => typed.trim(), contains: typed => root.others.includes(typed.trim()) })
        replacesText: root.slides.masters ? i18n("There is a master of this name") : i18n("There is a slide of this name")
        onChosen: (name) => root.slides.rename(root.slides.current, name)
    }
}
