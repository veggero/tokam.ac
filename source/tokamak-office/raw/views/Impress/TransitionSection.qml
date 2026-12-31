// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// The slide's transition, in the side panel.
Office.PanelSection {
    id: section

    title: i18nc("@title:group", "Transition")
    name: "transition"
    readonly property var transitions: Office.Editing.editor?.kindEditor?.transitions ?? null
    readonly property var now: section.transitions?.now ?? ({})
    Component {
        id: picture
        Office.TransitionPicture {
            transition: parent?.entry.transition ?? null
            playing: parent?.playing ?? false
        }
    }

    Office.SettingRow {
        label: i18nc("@label:listbox a transition", "Effect")
        Office.PopupField {
            text: section.transitions?.mixed ? i18nc("@info several values that differ", "Mixed") : section.transitions?.currentSet?.name ?? i18nc("no transition between slides", "None")
            popup: Office.GalleryPopover {
                sections: section.transitions?.sections ?? []
                current: section.transitions?.currentId ?? ""
                picture: picture
                columns: 4
                onPicked: (entry) => section.transitions.pick(entry)
            }
        }
    }
    Office.SettingRow {
        visible: (section.transitions?.currentSet?.variants.length ?? 0) > 1
        label: i18nc("@label:listbox of a transition", "Variant")
        Office.OptionsCombo {
            readonly property var variants: section.transitions?.currentSet?.variants ?? []
            options: variants.map(one => one.name)
            storedIndex: variants.findIndex(one => one.id === section.now.variant)
            onActivated: (index) => section.transitions.set({ variant: variants[index].id }, i18nc("@action:undo", "Change Transition"))
        }
    }
    Office.SettingRow {
        visible: !!section.transitions?.currentId
        label: i18nc("@label how long a transition takes", "Duration")
        Office.SecondsBox {
            Layout.fillWidth: true
            stored: section.now.duration ?? null
            onSettled: (value) => section.transitions.set({ duration: value }, i18nc("@action:undo", "Transition Duration"))
        }
    }
    Office.SettingRow {
        label: i18nc("@label when the next slide comes", "Next slide")
        Office.NextSlide {
            fill: true
            Layout.fillWidth: true
            after: section.now.after ?? null
            onPicked: (after) => section.transitions.setAfter(after)
        }
    }
    Office.SettingRow {
        visible: !((section.now.after ?? null) < 0)
        label: i18nc("@label how long a slide stays before the next one comes by itself", "Shown for")
        Office.SecondsBox {
            Layout.fillWidth: true
            stored: section.now.after ?? null
            onSettled: (value) => section.transitions.setAfter(value)
        }
    }
}
