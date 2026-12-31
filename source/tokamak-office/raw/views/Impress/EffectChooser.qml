// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Every effect, by its class: `more` adds the one picked, else it takes the place of the ones picked.
Office.GalleryPopover {
    id: root

    required property var animations
    property bool more: false
    property string kind: "entrance"
    readonly property var kinds: root.animations.classes.filter(one => one.id !== "media" || root.animations.hasMedia)

    searchable: true
    placeholderText: i18n("Search effects")
    current: root.more ? "" : root.animations.first?.effect ?? ""
    sections: root.animations.sectionsOf(root.kind)
    searched: root.kinds.reduce((all, one) => all.concat(root.animations.sectionsOf(one.id)), [])
    picture: Component {
        Office.EffectPicture {
            effect: parent?.entry.id ?? ""
            kind: parent?.entry.kind ?? ""
            variant: parent?.entry.variant ?? ""
            path: parent?.entry.path ?? ""
            playing: parent?.playing ?? false
        }
    }
    header: Component {
        Office.JoinedButtons {
            fill: true
            model: root.kinds.map(one => ({ text: one.text }))
            currentIndex: root.kinds.findIndex(one => one.id === root.kind)
            onActivated: (index) => root.kind = root.kinds[index].id
        }
    }
    onAboutToShow: if (!root.more && root.animations.first) root.kind = root.animations.first.class
    onPicked: (entry) => root.animations.choose(entry, root.more)
}
