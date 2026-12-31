// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The ways the picked effects can go.
Office.GalleryPopover {
    id: root

    required property var animations
    readonly property var first: root.animations.first

    sections: [{ title: "", entries: (root.animations.library.effects[root.first?.effect]?.variants ?? []).map(variant => ({ id: variant.id, text: root.animations.variantName(root.first.effect, variant) })) }]
    current: root.first?.variant ?? ""
    columns: Math.max(1, Math.min(4, sections[0].entries.length))
    picture: Component {
        Office.EffectPicture {
            effect: root.first?.effect ?? ""
            kind: root.first?.class ?? ""
            variant: parent?.entry.id ?? ""
            playing: parent?.playing ?? false
        }
    }
    onPicked: (entry) => root.animations.set({ variant: entry.id }, i18nc("@action:undo", "Effect Direction"), true)
}
