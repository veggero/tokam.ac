// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What is behind the slides picked: a fill as shapes have it, or the master's.
Office.FillSection {
    id: section

    required property Office.Slides slides
    title: i18nc("@title:group of a slide", "Background")
    name: "slide.background"
    behind: true
    Office.OfficeQuery { id: colors; document: Office.Editing.document; script: "background.colors"; follows: Office.OfficeQuery.Nothing }
    used: colors.value ?? []
    look: Office.ObjectLook { script: "background"; given: ({ slides: section.slides.picked }); follows: Office.OfficeQuery.Content; active: section.visible }

    buttons: Office.MiniButton {
        visible: !section.slides.masters && (section.look.now.own ?? false)
        icon.name: "edit-reset"
        tip: i18nc("@info:tooltip", "Take the background of the master again")
        onClicked: section.look.ask("reset", { title: i18nc("@action:undo", "Background") })
    }
}
