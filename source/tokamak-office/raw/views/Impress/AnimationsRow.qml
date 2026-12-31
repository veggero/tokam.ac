// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// What moves on the slide: an effect for what is selected, and how the picked ones go.
Office.CommandRow {
    id: row

    readonly property var editor: Office.Editing.editor?.kindEditor ?? null
    readonly property var animations: row.editor?.animations ?? null
    readonly property var first: row.animations?.first ?? null
    readonly property bool picked: !!row.first
    // Whether there is something an effect could go to.
    readonly property bool wanted: row.picked || (row.animations?.targets ?? 0) > 0
    readonly property var known: row.animations?.library.effects[row.first?.effect] ?? null
    Component {
        id: picture
        Office.EffectPicture {
            effect: parent?.entry.id ?? ""
            kind: parent?.entry.kind ?? ""
            variant: parent?.entry.variant ?? ""
            path: parent?.entry.path ?? ""
            playing: parent?.playing ?? false
        }
    }

    Office.CommandButton {
        id: play
        property bool shown: (row.animations?.effects.length ?? 0) > 0
        label: i18nc("@action:button plays what moves on the slide", "Play")
        tip: i18n("Play everything that moves on this slide")
        icon.name: "media-playback-start"
        labelled: true
        run: () => row.animations.play(null)
    }
    Office.RowField {
        id: hint
        property bool shown: !!row.animations?.ready && !row.wanted
        label: i18n("Select an object to animate it")
    }
    Office.CommandGallery {
        id: gallery
        property bool shown: row.wanted
        room: row.width - [play, add, start, variant, duration, delay, earlier, later, panel].reduce((sum, item) => sum + (item.shown === false ? 0 : item.implicitWidth + Kirigami.Units.smallSpacing), Kirigami.Units.gridUnit * 2.5)
        pictureWidth: Kirigami.Units.gridUnit * 1.5
        choices: row.animations?.usual ?? []
        current: !row.picked ? "" : row.animations.shared("effect") ?? "mixed"
        picture: picture
        moreText: i18n("All Effects")
        onPicked: (entry) => row.animations.choose(entry, !row.picked)
        popup: Office.EffectChooser { animations: row.animations; more: !row.picked }
    }
    Office.CommandMenuButton {
        id: add
        // With none picked the gallery adds.
        property bool shown: row.picked
        label: i18n("Add Effect")
        tip: i18n("One more effect for the same object")
        iconName: "list-add"
        labelled: true
        popup: Office.EffectChooser { animations: row.animations; more: true }
    }
    Office.CommandSeparator { property bool shown: row.picked }
    Office.CommandMenuButton {
        id: start
        property bool shown: row.picked
        // The last one while none is picked: an icon that changes out of sight is drawn over the one it had.
        property var trigger: null
        Binding on trigger {
            when: row.picked
            value: row.picked ? row.animations.triggerOf(row.first.trigger) : null
            restoreMode: Binding.RestoreNone
        }
        label: trigger?.text ?? ""
        tip: row.picked ? i18n("When it starts: %1", row.animations.startOf(row.first)) : ""
        iconName: trigger?.icon ?? "input-mouse-click-left"
        labelled: true
        popup: Office.TriggerMenu { animations: row.animations }
    }
    Office.CommandMenuButton {
        id: variant
        property bool shown: (row.known?.variants.length ?? 0) > 1 && row.animations.shared("effect") !== null
        label: row.picked ? row.animations.variantOf(row.first) : ""
        tip: i18n("Which way the effect goes")
        iconName: "transform-move"
        labelled: true
        popup: Office.VariantChooser { animations: row.animations }
    }
    Office.RowField {
        id: duration
        property bool shown: row.picked && row.first.duration > 0.002
        label: i18nc("@label how long an effect takes", "Duration")
        Office.SecondsBox {
            from: 0.01
            stored: row.animations?.shared("duration") ?? null
            onSettled: (value) => row.animations.set({ duration: value }, i18nc("@action:undo", "Effect Duration"), true)
        }
    }
    Office.RowField {
        id: delay
        property bool shown: row.picked
        label: i18nc("@label how long an effect waits", "Delay")
        Office.SecondsBox {
            stored: row.animations?.shared("delay") ?? null
            onSettled: (value) => row.animations.set({ delay: value }, i18nc("@action:undo", "Effect Delay"))
        }
    }
    Office.CommandButton {
        id: earlier
        property bool shown: row.picked
        enabled: row.animations?.canRise ?? false
        label: i18n("Move Earlier")
        tip: ""
        icon.name: "arrow-up"
        run: () => row.animations.shift(-1)
    }
    Office.CommandButton {
        id: later
        property bool shown: row.picked
        enabled: row.animations?.canSink ?? false
        label: i18n("Move Later")
        tip: ""
        icon.name: "arrow-down"
        run: () => row.animations.shift(1)
    }
    Office.CommandSeparator { property bool shown: play.shown || hint.shown || row.wanted }
    Office.CommandButton {
        id: panel
        label: i18n("Order")
        tip: i18n("The effects of this slide in order, and everything about each")
        icon.name: "view-list-details"
        labelled: true
        on: row.editor?.panels.shows("animations") ?? false
        run: () => row.editor.panels.toggle("animations")
    }
}
