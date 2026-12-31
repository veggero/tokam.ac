// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Plays a slide's transition or its animations over the slide being edited, where it is.
Item {
    id: root

    readonly property bool playing: root.what !== ""
    property string what
    property int part: 0
    property var effects: []

    function playTransition(part) { root.play("transition", part, []) }
    // effects: the ids of the ones to play, all when left out.
    function playAnimations(part, effects) { root.play("animations", part, effects ?? []) }
    function stop() { root.what = "" }

    function play(what, part, effects) {
        root.stop()
        root.part = part
        root.effects = effects
        root.what = what
        deck.fresh = false
        deck.load()
    }

    readonly property Item view: Office.Editing.view
    readonly property rect at: {
        // It follows the view as it scrolls and zooms.
        root.view?.scrollX; root.view?.scrollY; root.view?.zoom; root.width; root.height
        const size = Office.Editing.document?.size ?? Qt.size(1, 1)
        return root.view?.toView(Qt.rect(0, 0, size.width, size.height)) ?? Qt.rect(0, 0, 0, 0)
    }

    Office.ShowDeck {
        id: deck
        property bool fresh: false
        document: root.playing ? Office.Editing.document : null
        room: Qt.size(Math.round(root.at.width * Screen.devicePixelRatio), Math.round(root.at.height * Screen.devicePixelRatio))
        onChanged: fresh = ready
    }
    // The slide before it that is shown.
    readonly property int before: {
        for (let i = root.part - 1; i >= 0; --i) if (!deck.slides[i]?.hidden) return i
        return -1
    }
    Office.SlidePlay { id: old; deck: root.playing && deck.fresh ? deck : null; index: root.what === "transition" ? root.before : -1 }
    Office.SlidePlay { id: play; deck: root.playing && deck.fresh ? deck : null; index: root.part }
    readonly property bool ready: root.playing && deck.fresh && play.ready && (root.what !== "transition" || root.before < 0 || old.ready)

    // Esc, or a click anywhere, ends it.
    Shortcut { enabled: root.playing; sequence: "Escape"; onActivated: root.stop() }
    MouseArea { anchors.fill: parent; enabled: root.playing; onPressed: (mouse) => { root.stop(); mouse.accepted = false } }

    Item {
        x: Math.round(root.at.x)
        y: Math.round(root.at.y)
        width: root.at.width
        height: root.at.height
        visible: root.ready
        clip: true
        Office.SlideCanvas { id: front; anchors.fill: parent; play: play; layer.enabled: change.visible; visible: !change.visible }
        Rectangle {
            id: behind
            anchors.fill: parent
            color: "black"
            layer.enabled: true
            visible: false
            Office.SlideCanvas { anchors.fill: parent; play: old }
        }
        Office.SlideTransition {
            id: change
            anchors.fill: parent
            visible: root.what === "transition"
            transition: deck.slides[root.part]?.transition ?? {}
            from: behind
            to: front
        }
    }
    FrameAnimation {
        running: root.ready
        onRunningChanged: if (running) reset()
        onTriggered: {
            if (root.what === "animations") {
                // It stands a moment as it ends up.
                if (!play.preview(root.effects, elapsedTime) && !rest.running) rest.start()
                return
            }
            const length = Math.max(0.01, change.transition.type > 0 ? change.transition.duration : 0.01)
            const p = Math.min(1, elapsedTime / length)
            change.progress = !change.kind.eased ? p : p < 0.5 ? 4 * p * p * p : 1 - Math.pow(2 - 2 * p, 3) / 2
            if (p >= 1) root.stop()
        }
    }
    Timer { id: rest; interval: 350; onTriggered: root.stop() }
    onWhatChanged: rest.stop()
}
