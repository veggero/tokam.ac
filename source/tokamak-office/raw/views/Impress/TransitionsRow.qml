// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// How each slide comes after the one before.
Office.CommandRow {
    id: row

    readonly property var transitions: Office.Editing.editor?.kindEditor?.transitions ?? null
    readonly property var now: row.transitions?.now ?? ({})
    // Whether there is a transition to change.
    readonly property bool moves: !!row.transitions?.currentId
    Component {
        id: picture
        Office.TransitionPicture {
            transition: parent?.entry.transition ?? null
            playing: parent?.playing ?? false
        }
    }

    Office.CommandButton {
        id: play
        property bool shown: row.moves
        label: i18nc("@action:button plays the transition of the slide", "Play")
        tip: i18n("Play the transition of this slide")
        icon.name: "media-playback-start"
        labelled: true
        run: () => row.transitions.play()
    }
    Office.CommandGallery {
        id: gallery
        // What the others leave.
        room: row.width - [play, variant, duration, sound, next, all].reduce((sum, item) => sum + (item.shown === false ? 0 : item.implicitWidth + Kirigami.Units.smallSpacing), Kirigami.Units.gridUnit * 2)
        choices: row.transitions?.choices ?? []
        current: row.transitions?.currentId ?? ""
        picture: picture
        moreText: i18n("All Transitions")
        onPicked: (entry) => row.transitions.pick(entry)
        popup: Office.GalleryPopover {
            sections: row.transitions.sections
            current: row.transitions.currentId
            picture: picture
            columns: 6
            onPicked: (entry) => row.transitions.pick(entry)
        }
    }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        id: variant
        property bool shown: (row.transitions?.currentSet?.variants.length ?? 0) > 1
        label: row.transitions?.currentVariant?.name ?? ""
        tip: i18n("Which way the transition goes")
        labelled: true
        iconName: "auto-transition"
        popup: Office.GalleryPopover {
            sections: [{ title: "", entries: row.transitions.currentSet?.variants.map(one => ({ id: one.id, text: one.name, transition: one })) ?? [] }]
            current: row.transitions.now.variant ?? ""
            picture: picture
            columns: Math.min(4, sections[0].entries.length)
            tileWidth: Kirigami.Units.gridUnit * 6
            onPicked: (entry) => row.transitions.set({ variant: entry.id }, i18nc("@action:undo", "Change Transition"))
        }
    }
    Office.RowField {
        id: duration
        property bool shown: row.moves
        label: i18nc("@label how long a transition takes", "Duration")
        Office.SecondsBox {
            stored: row.now.duration ?? null
            onSettled: (value) => row.transitions.set({ duration: value }, i18nc("@action:undo", "Transition Duration"))
        }
    }
    Office.CommandMenuButton {
        id: sound
        label: row.now.sound ? Office.SoundNames.of(row.now.sound, row.transitions.sounds) : i18nc("@action:button that a slide comes with", "Sound")
        tip: i18n("What is heard as the slide comes")
        labelled: true
        iconName: row.now.sound === "stop" ? "player-volume-muted" : "player-volume"
        popup: Office.SoundPopover {
            sounds: row.transitions.sounds
            sound: row.now.sound
            loops: true
            loop: row.now.loop ?? false
            onPicked: (sound) => row.transitions.set({ sound: sound }, i18nc("@action:undo", "Transition Sound"))
            onLoopAsked: (wanted) => row.transitions.set({ loop: wanted }, i18nc("@action:undo", "Transition Sound"))
        }
    }
    Office.CommandSeparator {}
    Office.RowField {
        id: next
        label: i18nc("@label when the next slide comes", "Next slide")
        Office.NextSlide {
            after: row.now.after ?? null
            onPicked: (after) => row.transitions.setAfter(after)
        }
    }
    Office.CommandButton {
        id: all
        property bool shown: (row.transitions?.document.parts ?? 0) > 1
        label: i18n("Apply to All")
        tip: i18n("Every slide comes as this one, with the same sound and timing")
        icon.name: "edit-duplicate"
        labelled: true
        run: () => row.transitions.applyToAll()
    }
}
