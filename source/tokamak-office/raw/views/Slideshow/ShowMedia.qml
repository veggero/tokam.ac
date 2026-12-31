// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtMultimedia
import Office as Office

// A video or a sound on a slide, where it is. It starts with the slide, or when an effect says so, and stops and goes on at a click.
Item {
    id: root

    required property var media
    required property Item stage
    readonly property Office.SlideShow show: root.stage.show
    // Stopped by the show's own pause, to go on with it.
    property bool held: false
    // Whether it has started, or an effect said what to do with it.
    property bool told: false
    // With the slide, or once its effects have brought it.
    function begin() {
        if (root.told || root.media.commanded || !root.visible) return
        root.told = true
        player.play()
    }
    onVisibleChanged: root.begin()
    Component.onCompleted: root.begin()

    MediaPlayer {
        id: player
        source: root.media.file
        loops: root.media.loop ? MediaPlayer.Infinite : 1
        videoOutput: picture
        audioOutput: AudioOutput { muted: root.media.mute; volume: Math.pow(10, root.media.volume / 20) }
        // One that waits shows its first picture.
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && root.media.commanded && !root.told) pause()
    }
    VideoOutput {
        id: picture
        anchors.fill: parent
        visible: player.hasVideo
        // And its last one once it is over.
        endOfStreamPolicy: VideoOutput.KeepLastFrame
        fillMode: VideoOutput.Stretch
    }
    Connections {
        target: root.show
        // com.sun.star.presentation.EffectCommands
        function onMediaRequested(shape, command, from) {
            if (shape !== root.media.shape) return
            root.told = true
            if (command === 2) {
                player.position = from * 1000
                player.play()
            } else if (command === 3) player.playing ? player.pause() : player.play()
            else if (command === 4) player.stop()
        }
        function onPausedChanged() {
            if (!root.show.paused) return root.held && player.play()
            root.held = player.playing
            player.pause()
        }
    }
    TapHandler {
        enabled: root.stage.clickable
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: player.playing ? player.pause() : player.play()
    }
}
